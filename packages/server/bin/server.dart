import 'dart:convert';
import 'dart:math';

import 'package:genkit/genkit.dart';
import 'package:genkit_demo_server/schemas/trip_schemas.dart';
import 'package:genkit_google_genai/genkit_google_genai.dart';
import 'package:genkit_shelf/genkit_shelf.dart';
import 'package:schemantic/schemantic.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

/// CORS middleware for browser-based clients.
Middleware corsMiddleware() {
  const corsHeaders = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  };

  Response? handlePreflight(Request request) {
    if (request.method == 'OPTIONS') {
      return Response.ok('', headers: corsHeaders);
    }
    return null;
  }

  return (Handler innerHandler) {
    return (Request request) async {
      final preflight = handlePreflight(request);
      if (preflight != null) return preflight;

      final response = await innerHandler(request);
      return response.change(headers: corsHeaders);
    };
  };
}

/// Logging middleware — prints request and response details.
Middleware loggingMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      final stopwatch = Stopwatch()..start();
      final method = request.method;
      final path = request.requestedUri.path;

      // Read and log request body (re-create request with same body).
      final requestBody = await request.readAsString();
      _logRequest(method, path, requestBody);

      final forwardedRequest = request.change(body: requestBody);
      final response = await innerHandler(forwardedRequest);

      // Read and log response body (re-create response with same body).
      final responseBody = await response.readAsString();
      stopwatch.stop();
      _logResponse(response.statusCode, stopwatch.elapsed, responseBody);

      return response.change(body: responseBody);
    };
  };
}

void _logRequest(String method, String path, String body) {
  print('');
  print('${'─' * 60}');
  print('→ $method $path');
  if (body.isNotEmpty) {
    try {
      final json = jsonDecode(body);
      final pretty = const JsonEncoder.withIndent('  ').convert(json);
      print('  Body: $pretty');
    } catch (_) {
      final preview = body.length > 200 ? '${body.substring(0, 200)}…' : body;
      print('  Body: $preview');
    }
  }
}

void _logResponse(int status, Duration elapsed, String body) {
  final ms = elapsed.inMilliseconds;
  print('← $status (${ms}ms)');
  if (body.isNotEmpty) {
    try {
      final json = jsonDecode(body);
      final pretty = const JsonEncoder.withIndent('  ').convert(json);
      // Truncate long responses to keep the terminal readable.
      final lines = pretty.split('\n');
      if (lines.length > 30) {
        print('  Body: ${lines.take(30).join('\n  ')}');
        print('  … (${lines.length - 30} more lines)');
      } else {
        print('  Body: $pretty');
      }
    } catch (_) {
      final preview = body.length > 300 ? '${body.substring(0, 300)}…' : body;
      print('  Body: $preview');
    }
  }
  print('${'─' * 60}');
}

// ---------------------------------------------------------------------------
// Mock weather data for the fetchWeather tool.
// ---------------------------------------------------------------------------

final _random = Random();

const _conditions = ['Sunny', 'Partly Cloudy', 'Cloudy', 'Rainy', 'Stormy'];

WeatherInfo _mockWeather(String city) {
  final temp = 15 + _random.nextInt(20); // 15–34 °C
  final condition = _conditions[_random.nextInt(_conditions.length)];
  return WeatherInfo(
    city: city,
    temperatureCelsius: temp,
    condition: condition,
    summary: '$city: $temp°C, $condition.',
  );
}

// ---------------------------------------------------------------------------
// Server entry point
// ---------------------------------------------------------------------------

void main() async {
  final geminiPlugin = googleAI();

  // Model Action for shelf (proxying raw requests from the Flutter chat).
  final geminiModelAction = geminiPlugin.model('gemini-3.1-flash-lite-preview');

  // Model reference for ai.generate() inside flows.
  final geminiModelRef = googleAI.gemini('gemini-3.1-flash-lite-preview');

  // Initialise Genkit with the Google AI plugin.
  final ai = Genkit(plugins: [geminiPlugin]);

  // -- Tool: fetchWeather ---------------------------------------------------
  // The model can call this tool during generation to look up weather data.
  ai.defineTool<WeatherQuery, WeatherInfo>(
    name: 'fetchWeather',
    description:
        'Fetches current weather conditions for a given city. '
        'Use this tool to check the weather at the trip destination.',
    inputSchema: WeatherQuery.$schema,
    outputSchema: WeatherInfo.$schema,
    fn: (query, _) async {
      print('  🔧 Tool called: fetchWeather(${query.city})');
      return _mockWeather(query.city);
    },
  );

  // -- Flow: planTrip -------------------------------------------------------
  // A type-safe flow that builds a multi-day itinerary using the model and
  // the fetchWeather tool.
  final tripPlannerFlow = ai.defineFlow<TripRequest, String, void, void>(
    name: 'planTrip',
    inputSchema: TripRequest.$schema,
    outputSchema: SchemanticType.string(),
    fn: (request, _) async {
      final response = await ai.generate(
        model: geminiModelRef,
        prompt:
            'Build a detailed ${request.days}-day travel itinerary for '
            '${request.destination}. '
            'First, use the fetchWeather tool to check current conditions '
            'at ${request.destination}, then incorporate the weather into '
            'your recommendations. '
            'Format the itinerary in Markdown with day-by-day headings.',
        toolNames: ['fetchWeather'],
      );
      return response.text;
    },
  );

  // -- Routes ---------------------------------------------------------------
  final router = Router()
    // Existing: raw model proxy for the chat screen.
    ..post(
      '/api/gemini-model',
      shelfHandler(
        geminiModelAction,
        contextProvider: (req) async => {'customAuth': true},
      ),
    )
    // New: trip planner flow endpoint.
    ..post(
      '/api/planTrip',
      shelfHandler(
        tripPlannerFlow,
        contextProvider: (req) async => {'customAuth': true},
      ),
    );

  final handler = const Pipeline()
      .addMiddleware(corsMiddleware())
      .addMiddleware(loggingMiddleware())
      .addHandler(router.call);

  final server = await io.serve(handler, 'localhost', 8080);
  print('Server listening on http://localhost:${server.port}');
  print('  POST /api/gemini-model  → raw model proxy (chat)');
  print('  POST /api/planTrip      → trip planner flow (tool calling)');
}

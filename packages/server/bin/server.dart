import 'dart:convert';

import 'package:genkit_google_genai/genkit_google_genai.dart';
import 'package:genkit_shelf/genkit_shelf.dart';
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

// Backend securely proxies requests to the model
void main() async {
  final geminiApi = googleAI();
  final targetModel = geminiApi.model('gemini-3.1-flash-lite-preview');
  final router = Router()
    ..post(
      '/api/gemini-model',
      shelfHandler(
        targetModel,
        // Insert custom authorization logic here
        contextProvider: (req) async => {'customAuth': true},
      ),
    );

  final handler = const Pipeline()
      .addMiddleware(corsMiddleware())
      .addMiddleware(loggingMiddleware())
      .addHandler(router.call);

  final server = await io.serve(handler, 'localhost', 8080);
  print('Server listening on http://localhost:${server.port}');
}

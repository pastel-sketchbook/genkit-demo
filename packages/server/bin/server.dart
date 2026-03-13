import 'dart:convert';
import 'dart:io';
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
/// Skips binary responses (images) to avoid corrupting the stream.
Middleware loggingMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      final stopwatch = Stopwatch()..start();
      final method = request.method;
      final path = request.requestedUri.path;

      // Skip detailed logging for image requests (binary responses).
      if (path.startsWith('/api/images/') ||
          path.startsWith('/api/image-proxy')) {
        final response = await innerHandler(request);
        stopwatch.stop();
        print('');
        print('${'─' * 60}');
        print('→ $method $path');
        print(
          '← ${response.statusCode} (${stopwatch.elapsedMilliseconds}ms) [image]',
        );
        print('${'─' * 60}');
        return response;
      }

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
// Wikipedia page-image lookup (free, no API key).
// ---------------------------------------------------------------------------

final _httpClient = HttpClient()
  ..userAgent = 'GenkitDemo/1.0 (educational project)';

/// In-memory image cache. The searchImage tool fetches the image bytes
/// eagerly and stores them here keyed by a short numeric ID. The Flutter
/// app loads images from `/api/images/<id>` — a clean URL that works
/// perfectly in Markdown `![alt](url)` syntax and avoids all cross-origin
/// issues on Flutter web.
final _imageCache = <String, _CachedImage>{};
int _nextImageId = 1;

class _CachedImage {
  _CachedImage(this.bytes, this.contentType);
  final List<int> bytes;
  final String contentType;
}

/// Fetches image bytes from [remoteUrl] and stores them in [_imageCache].
/// Returns the local proxy URL `http://localhost:8080/api/images/<id>`.
Future<String?> _cacheImage(String remoteUrl) async {
  try {
    final uri = Uri.parse(remoteUrl);
    final request = await _httpClient.getUrl(uri);
    final response = await request.close();
    final bytes = await response.fold<List<int>>(
      <int>[],
      (prev, chunk) => prev..addAll(chunk),
    );
    if (bytes.isEmpty) return null;

    final contentType =
        response.headers.contentType?.toString() ?? 'image/jpeg';
    final id = '${_nextImageId++}';
    _imageCache[id] = _CachedImage(bytes, contentType);
    return 'http://localhost:8080/api/images/$id';
  } catch (e) {
    print('  ⚠ Failed to cache image from "$remoteUrl": $e');
    return null;
  }
}

/// Queries the Wikipedia page-images API for a thumbnail of [query].
/// Eagerly fetches and caches the image bytes, returning a clean local URL.
Future<ImageResult> _fetchWikipediaImage(String query) async {
  final uri = Uri.https('en.wikipedia.org', '/w/api.php', {
    'action': 'query',
    'titles': query,
    'prop': 'pageimages',
    'format': 'json',
    'pithumbsize': '800',
    'redirects': '1',
  });

  try {
    final request = await _httpClient.getUrl(uri);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    final json = jsonDecode(body) as Map<String, dynamic>;

    final pages =
        (json['query'] as Map<String, dynamic>?)?['pages']
            as Map<String, dynamic>?;

    if (pages != null) {
      for (final page in pages.values) {
        final thumbnail =
            (page as Map<String, dynamic>)['thumbnail']
                as Map<String, dynamic>?;
        if (thumbnail != null && thumbnail['source'] != null) {
          final remoteUrl = thumbnail['source'] as String;
          final localUrl = await _cacheImage(remoteUrl);
          if (localUrl != null) {
            return ImageResult(
              url: localUrl,
              alt: query,
              source: 'Wikimedia Commons',
            );
          }
        }
      }
    }
  } catch (e) {
    print('  ⚠ Wikipedia image lookup failed for "$query": $e');
  }

  // No image found — return empty URL so the model knows.
  return ImageResult(url: '', alt: query, source: 'No image found');
}

// ---------------------------------------------------------------------------
// Markdown post-processing — rewrites ALL image URLs to local cache.
// ---------------------------------------------------------------------------

/// Matches Markdown image syntax: ![alt text](url)
final _markdownImagePattern = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');

/// Scans [markdown] for `![alt](url)` patterns. For every URL that is NOT
/// already a localhost `/api/images/<id>` URL, fetches the remote image,
/// stores it in [_imageCache], and replaces the URL with the local cache
/// URL. This guarantees the Flutter web client never hits cross-origin issues.
Future<String> _rewriteImageUrls(String markdown) async {
  final matches = _markdownImagePattern.allMatches(markdown).toList();
  if (matches.isEmpty) return markdown;

  // Process all matches and collect replacements.
  // Work backwards so offsets remain valid after each replacement.
  var result = markdown;
  for (final match in matches.reversed) {
    final alt = match.group(1)!;
    final originalUrl = match.group(2)!;

    // Skip URLs that are already cached locally.
    if (originalUrl.contains('localhost') &&
        originalUrl.contains('/api/images/')) {
      continue;
    }

    print('  Caching image: $originalUrl');
    final localUrl = await _cacheImage(originalUrl);
    if (localUrl != null) {
      final replacement = '![$alt]($localUrl)';
      result = result.replaceRange(match.start, match.end, replacement);
    }
    // If caching failed, leave the original URL in place (error placeholder
    // will show on the client side).
  }

  return result;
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

  // -- Tool: searchImage ----------------------------------------------------
  // The model can call this tool to find images of places, landmarks, and
  // local dishes via the Wikipedia page-images API (free, no key needed).
  ai.defineTool<ImageQuery, ImageResult>(
    name: 'searchImage',
    description:
        'Searches for a photo of a notable place, landmark, or local dish '
        'using Wikipedia. Returns a thumbnail URL and alt text. '
        'Use this to illustrate attractions and food recommendations in the '
        'itinerary. Pass the most well-known English name for best results.',
    inputSchema: ImageQuery.$schema,
    outputSchema: ImageResult.$schema,
    fn: (query, _) async {
      print('  🔧 Tool called: searchImage("${query.query}")');
      final result = await _fetchWikipediaImage(query.query);
      if (result.url.isEmpty) {
        print('     → No image found');
      } else {
        print('     → ${result.url}');
      }
      return result;
    },
  );

  // -- Flow: planTrip -------------------------------------------------------
  // A type-safe flow that builds a multi-day itinerary using the model and
  // the fetchWeather + searchImage tools.
  final tripPlannerFlow = ai.defineFlow<TripRequest, String, void, void>(
    name: 'planTrip',
    inputSchema: TripRequest.$schema,
    outputSchema: SchemanticType.string(),
    fn: (request, _) async {
      final response = await ai.generate(
        model: geminiModelRef,
        maxTurns: 15,
        prompt:
            'Build a detailed ${request.days}-day travel itinerary for '
            '${request.destination}.\n\n'
            'INSTRUCTIONS:\n'
            '1. First, use the fetchWeather tool to check current conditions '
            'at ${request.destination} and weave the weather into your advice.\n'
            '2. For EACH day, recommend:\n'
            '   - Key attractions or activities to visit.\n'
            '   - **Specific places to eat and drink** — name real, well-known '
            'restaurants, cafes, street-food stalls, bars, or tea houses that '
            'the destination is famous for. Explain what to order and why it is '
            'special.\n'
            '3. Use the searchImage tool to find photos of:\n'
            '   - Major landmarks and attractions mentioned.\n'
            '   - Iconic local dishes or the restaurants themselves.\n'
            '   Search at least 3–5 images across the full itinerary.\n'
            '4. When the searchImage tool returns a non-empty URL, embed the '
            'image in your Markdown output using `![alt text](url)` syntax.\n'
            '   If the URL is empty, do NOT embed an image for that item.\n\n'
            'FORMAT:\n'
            '- Use Markdown with day-by-day headings (## Day 1, ## Day 2, …).\n'
            '- Under each day, use ### sub-headings for "Morning", "Afternoon", '
            '"Evening / Dinner".\n'
            '- Bold the names of restaurants and dishes.\n'
            '- Keep the tone enthusiastic but concise.',
        toolNames: ['fetchWeather', 'searchImage'],
      );

      // Post-process: rewrite ALL image URLs (from tool results AND model's
      // own knowledge) to localhost-cached URLs. This is the key fix for
      // Flutter web's CanvasKit cross-origin image limitation.
      final rewritten = await _rewriteImageUrls(response.text);
      return rewritten;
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
    )
    // Image store — serves cached images by ID. Clean URLs like
    // /api/images/1 that work perfectly in Markdown image syntax.
    ..get('/api/images/<id>', (Request request, String id) {
      final cached = _imageCache[id];
      if (cached == null) {
        return Response.notFound('Image not found.');
      }
      return Response.ok(
        cached.bytes,
        headers: {
          'Content-Type': cached.contentType,
          'Cache-Control': 'public, max-age=86400',
        },
      );
    })
    // General image proxy — the Flutter app rewrites any non-localhost
    // image URL to go through this endpoint, avoiding cross-origin issues.
    ..get('/api/image-proxy', (Request request) async {
      final url = request.requestedUri.queryParameters['url'];
      if (url == null || url.isEmpty) {
        return Response.badRequest(body: 'Missing "url" query parameter.');
      }
      try {
        final uri = Uri.parse(url);
        final imgRequest = await _httpClient.getUrl(uri);
        final imgResponse = await imgRequest.close();
        final bytes = await imgResponse.fold<List<int>>(
          <int>[],
          (prev, chunk) => prev..addAll(chunk),
        );
        final contentType =
            imgResponse.headers.contentType?.toString() ?? 'image/jpeg';
        return Response.ok(
          bytes,
          headers: {
            'Content-Type': contentType,
            'Cache-Control': 'public, max-age=86400',
          },
        );
      } catch (e) {
        print('  ⚠ Image proxy failed for "$url": $e');
        return Response.internalServerError(body: 'Image proxy error.');
      }
    });

  final handler = const Pipeline()
      .addMiddleware(corsMiddleware())
      .addMiddleware(loggingMiddleware())
      .addHandler(router.call);

  final server = await io.serve(handler, 'localhost', 8080);
  print('Server listening on http://localhost:${server.port}');
  print('  POST /api/gemini-model   → raw model proxy (chat)');
  print('  POST /api/planTrip       → trip planner flow (weather + images)');
  print('  GET  /api/images/<id>    → cached image store');
  print('  GET  /api/image-proxy    → general image proxy for Flutter web');
}

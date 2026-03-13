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
      .addHandler(router.call);

  final server = await io.serve(handler, 'localhost', 8080);
  print('Server listening on http://localhost:${server.port}');
}

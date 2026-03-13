# 0003 — Image Search and Cross-Origin Caching

**Status:** Accepted  
**Date:** 2026-03-13

## Context

The trip planner (0002) generates markdown itineraries with day-by-day headings, weather integration, and food/drink recommendations. But the output is text-only. Users requested **images of landmarks and local dishes** embedded in the itinerary — a visual scrapbook feel with scotch-tape framing and pastel accents.

Two constraints shaped the design:

1. **No extra API keys.** The demo uses only a Gemini API key. Image sources must be free and keyless.
2. **Flutter web (CanvasKit renderer) cannot load cross-origin images.** Even with correct CORS headers (`Access-Control-Allow-Origin: *`), `Image.network()` silently fails for URLs outside `localhost` when running in CanvasKit mode. This is a well-known Flutter web limitation, not a server-side issue.

## Decision

### Image Source: Wikipedia Page-Images API

The [Wikipedia page-images API](https://www.mediawiki.org/wiki/Extension:PageImages) provides free, keyless thumbnail images for any Wikipedia article:

```
GET https://en.wikipedia.org/w/api.php
  ?action=query&titles=Eiffel+Tower&prop=pageimages
  &format=json&pithumbsize=800&redirects=1
```

- **Coverage:** Good for landmarks (Eiffel Tower, Colosseum), food items (Ramen, Croissant), and cities. Wikipedia has images for most subjects a travel itinerary would mention.
- **Quality:** `pithumbsize=800` returns reasonably sized thumbnails suitable for mobile/web display.
- **Rate limits:** Generous for educational use. We set `User-Agent: GenkitDemo/1.0` per Wikimedia's API etiquette guidelines.
- **Licensing:** Wikimedia Commons images are freely licensed (CC-BY-SA, public domain, etc.).

### Genkit Tool: `searchImage`

Image lookup is exposed as a Genkit tool so the model can decide **when** and **what** to search:

```dart
ai.defineTool<ImageQuery, ImageResult>(
  name: 'searchImage',
  description: 'Searches for a photo of a notable place, landmark, '
      'or local dish using Wikipedia...',
  inputSchema: ImageQuery.$schema,
  outputSchema: ImageResult.$schema,
  fn: (query, _) async => _fetchWikipediaImage(query.query),
);
```

The tool eagerly fetches the image bytes and stores them in an in-memory cache, returning a clean localhost URL (`http://localhost:8080/api/images/1`) rather than the remote Wikimedia URL. This pre-caching is essential for the cross-origin fix described below.

### `maxTurns: 15` — Accommodating Multiple Tool Calls

Genkit's `ai.generate()` defaults to `maxTurns: 5`. With `fetchWeather` plus multiple `searchImage` calls (3-5 images per itinerary), the model easily exceeds this limit. We set `maxTurns: 15` to give the model room to call tools iteratively without hitting the turn ceiling.

### Server-Side Markdown Post-Processing

**This is the key architectural decision.** The model generates markdown with image URLs from two sources:

1. **Tool results** — `searchImage` returns localhost-cached URLs (already safe).
2. **Model's own knowledge** — Gemini sometimes embeds Wikipedia image URLs directly from its training data, bypassing the tool entirely (e.g., `https://upload.wikimedia.org/wikipedia/commons/...`).

We cannot control which source the model uses. Therefore, we post-process the complete markdown output **after** `ai.generate()` returns:

```dart
Future<String> _rewriteImageUrls(String markdown) async {
  final matches = _markdownImagePattern.allMatches(markdown).toList();
  for (final match in matches.reversed) {
    final originalUrl = match.group(2)!;
    if (originalUrl.contains('localhost') &&
        originalUrl.contains('/api/images/')) continue;
    final localUrl = await _cacheImage(originalUrl);
    if (localUrl != null) {
      result = result.replaceRange(match.start, match.end, replacement);
    }
  }
  return result;
}
```

The regex `!\[([^\]]*)\]\(([^)]+)\)` matches all markdown image references. For each non-localhost URL, the server fetches the remote image, stores bytes in the in-memory cache, and replaces the URL with `/api/images/<id>`. Matches are processed in reverse order so string offsets remain valid after each replacement.

**Result:** Every `![alt](url)` in the final response points to `localhost:8080`, which Flutter web loads without cross-origin issues.

### In-Memory Image Cache

```dart
final _imageCache = <String, _CachedImage>{};

class _CachedImage {
  _CachedImage(this.bytes, this.contentType);
  final List<int> bytes;
  final String contentType;
}
```

Images are stored as raw bytes with their content type. The server exposes them at `GET /api/images/<id>` with `Cache-Control: public, max-age=86400`.

**Why in-memory, not disk?** This is a demo. The cache lives for the server's lifetime and is lost on restart. A production system would use a file cache or object storage. The simplicity is intentional — the focus is on demonstrating the Genkit tool-calling pattern, not building a production image CDN.

### Clean URL Design

Early iterations used query-parameter proxy URLs:

```
http://localhost:8080/api/image-proxy?url=https%3A%2F%2Fupload.wikimedia.org%2F...
```

This broke `flutter_markdown`'s image parsing — the `?` and `%` characters in the URL caused the markdown renderer to not recognize `![alt](url)` syntax. The fix was switching to clean path-based URLs:

```
http://localhost:8080/api/images/1
```

These parse correctly in every markdown renderer.

### App-Side Image Widgets

Both screens (`main.dart` chat, `trip_planner_screen.dart` itinerary) use custom image widgets with:

- **Shadow frame** — two-layer `BoxShadow` (12px blur for depth + 4px subtle for grounding)
- **Scotch-tape strips** — two semi-transparent pastel rectangles per image, deterministically positioned using `uri.hashCode` as a seed for color and rotation selection
- **Loading indicator** — `CircularProgressIndicator` with download progress via `loadingBuilder`
- **Minimum height constraint** — ensures the image area is visible during loading (120px itinerary, 80px chat)
- **Error placeholder** — "image not supported" icon when loading fails

The scotch-tape colors cycle through five pastel options (`lavender`, `rose`, `sage`, `peach`, `sky`) at `0x77` alpha (semi-transparent). Rotation angles range from -0.21 to +0.24 radians for a hand-placed feel.

## Alternatives Considered

| Alternative | Why Not |
|---|---|
| **Google Custom Search API** | Requires an API key and a programmable search engine ID. Violates the "no extra keys" constraint. |
| **Unsplash API** | Free tier requires registration and an API key. |
| **CORS proxy on server** | Tried first (`/api/image-proxy?url=...`). Query-param URLs break markdown parsing. Even with clean proxying, Flutter web CanvasKit still fails on cross-origin redirects. |
| **Client-side URL rewriting** | The Flutter app rewrote URLs to go through `/api/image-proxy`. This failed because: (a) the proxy URL format broke markdown, (b) CanvasKit cross-origin issues persisted even through the proxy. Server-side rewriting before the markdown reaches the client is the only reliable solution. |
| **HTML renderer instead of CanvasKit** | Flutter's HTML renderer can load cross-origin images, but CanvasKit is the default and recommended renderer for production Flutter web. Switching renderers to fix one feature is not a good trade-off. |
| **Prompt engineering to force tool use** | We tried instructing the model to "only use URLs from the searchImage tool." Gemini frequently ignores this and embeds URLs from training data anyway. Post-processing catches both sources. |

## Gotchas and Pitfalls

1. **The model bypasses tools.** Even with explicit prompting ("use the searchImage tool for all images"), Gemini often embeds `upload.wikimedia.org` URLs directly from training data. The post-processing regex is essential — you cannot rely on tool-returned URLs being the only image source.

2. **`maxTurns` default is 5.** With `fetchWeather` + 3-5 `searchImage` calls, the model hits the turn limit and stops generating. Symptoms: truncated itinerary, missing images for later days. Set `maxTurns: 15` or higher.

3. **Reverse-order replacement.** When replacing substrings in a string by offset, process matches from last to first. Forward-order replacement shifts all subsequent offsets, causing incorrect replacements or index-out-of-range errors.

4. **CanvasKit cross-origin is a silent failure.** `Image.network()` doesn't throw — it renders nothing. No error in the console, no error widget triggered. Without an explicit `errorBuilder` and `loadingBuilder`, images silently disappear.

5. **Wikipedia API needs `redirects=1`.** Many search terms (e.g., "Ramen") redirect to the canonical article name. Without `redirects=1`, the API returns no results for redirected titles.

6. **`flutter_markdown` image builders.** `imageBuilder` is deprecated in `flutter_markdown` 0.7.7+1. Use `sizedImageBuilder` instead. It receives a `MarkdownImageConfig` with `uri`, `title`, `alt`, `width`, `height` fields.

## Consequences

- **Positive:** Itineraries now include visual content — landmarks and food images with a scrapbook aesthetic. The server-side caching pattern completely eliminates cross-origin issues regardless of image source. The Wikipedia API provides adequate coverage for travel-related queries without requiring additional API keys.
- **Negative:** In-memory cache means images are lost on server restart. The Wikipedia API occasionally returns low-quality or irrelevant thumbnails for obscure queries. The post-processing step adds latency (fetching and caching images sequentially after generation).
- **Next:** Consider parallelizing the image fetch/cache step in `_rewriteImageUrls()` to reduce latency. Consider adding a general image proxy endpoint for the chat screen (which doesn't go through the `planTrip` flow). Consider persisting the cache to disk for across-restart durability.

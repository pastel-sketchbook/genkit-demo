# Genkit Dart Demo

An educational demo exploring [Genkit Dart](https://genkit.dev/docs/dart/get-started/) — Google's open-source AI framework for Dart and Flutter. This repo is a hands-on learning resource for understanding how Genkit works: model-agnostic AI calls, type-safe flows, tool calling, structured input, remote models, and the Developer UI.

Each feature is built incrementally, with architecture decisions documented in `docs/rationale/` so you can follow the reasoning behind every choice.

```
┌──────────────────────────┐        ┌──────────────────────────────────────┐
│   Flutter App            │        │   Dart Server                        │
│   (packages/app)         │        │   (packages/server)                  │
│                          │        │                                      │
│  ┌─ Chat ──────────────┐ │  POST  │  /api/gemini-model                   │
│  │ defineRemoteModel   │─┼───────▶│  shelfHandler(model)                 │
│  │ ai.generate()       │ │        │                                      │
│  └─────────────────────┘ │        │  ┌─ Genkit ───────────────────────┐  │
│                          │        │  │                                │  │
│  ┌─ Trip Planner ──────┐ │  POST  │  │  fetchWeather tool             │  │
│  │ defineRemoteAction  ├─┼───────▶│  │  searchImage tool ─────────────┤──┼──▶ Wikipedia API
│  │ (planTrip)          │ │        │  │  planTrip flow ────────────────┤──┼──▶ Gemini API
│  └─────────────────────┘ │        │  │    ai.generate(maxTurns: 15)   │  │
│                          │        │  │    _rewriteImageUrls()         │  │
│  ┌─ Image widgets ─────┐ │  GET   │  └────────────────────────────────┘  │
│  │ scotch-tape frames  │─┼───────▶│  /api/images/<id> (cached store)     │
│  │ shadow + loading    │ │        │                                      │
│  └─────────────────────┘ │        │  In-memory image cache               │
│                          │        │  (fetched from Wikipedia, served     │
│  BottomNavBar            │        │  as localhost to avoid cross-origin) │
│  [Chat | Trip]           │        │                                      │
└──────────────────────────┘        └──────────────────────────────────────┘
```

## Screenshots

| Chat | Trip Planner |
|------|-------------|
| ![Chat screen](screenshots/genkit-demo-chat.png) | ![Trip Planner screen](screenshots/genkit-demo-trip.png) |

## Purpose

This is not a production application. It is a **learning-by-building** demo that explores Genkit Dart's capabilities one feature at a time. The goals are:

1. **Understand Genkit's API surface** — `Genkit`, `Model`, `ModelRef`, flows, tools, remote models, remote actions, and how they fit together
2. **See both integration patterns** — remote model proxy (chat) vs. remote action (trip planner flow)
3. **Learn the type system** — schemantic `@Schema()` code generation, `SchemanticType`, and end-to-end type safety
4. **Document non-obvious details** — the `docs/rationale/` ADRs record API gotchas, import paths, and design trade-offs discovered by reading Genkit's source code

## What This Demonstrates

| Feature | Genkit concept | Where |
|---|---|---|
| Chat with Gemini | `defineRemoteModel()` + `ai.generate()` | `packages/app/lib/main.dart` |
| Model proxy endpoint | `shelfHandler(model)` + `contextProvider` | `packages/server/bin/server.dart` |
| Trip planner flow | `ai.defineFlow()` with typed input/output | `packages/server/bin/server.dart` |
| Weather tool calling | `ai.defineTool()` invoked by the model mid-generation | `packages/server/bin/server.dart` |
| Image search tool | `ai.defineTool()` querying Wikipedia page-images API | `packages/server/bin/server.dart` |
| Server-side image caching | Post-process markdown to rewrite URLs to localhost cache | `packages/server/bin/server.dart` |
| Scrapbook image widgets | Scotch-tape strips, shadow frames, loading indicators | Both app screens |
| Structured input schemas | `@Schema()` + `build_runner` code gen | `packages/server/lib/schemas/trip_schemas.dart` |
| Remote flow invocation | `defineRemoteAction()` from Flutter | `packages/app/lib/trip_planner_screen.dart` |
| Bottom navigation shell | `IndexedStack` preserving screen state | `packages/app/lib/main.dart` |
| Markdown rendering | `flutter_markdown_plus` with custom image builders | Both screens |
| Syntax highlighting | `highlight` + `flutter_highlight` themes in custom `MarkdownElementBuilder` | `packages/app/lib/syntax_highlight.dart` |
| Pastel sketchbook UI | Custom theme with DM Serif Display, Nunito, warm gradients | `packages/app/lib/theme.dart` |

## Prerequisites

- **Dart SDK** >= 3.10
- **Flutter** >= 3.41
- **Gemini API key** — get one free at [aistudio.google.com/apikey](https://aistudio.google.com/apikey)
- **Genkit CLI** — `npm install -g genkit-cli` (required for Developer UI)
- **melos-rs** (optional) — `cargo install melos-rs` for workspace commands

## Quick Start

### 1. Clone and bootstrap

```bash
git clone <repo-url> && cd genkit-demo
melos-rs bs          # or: cd packages/server && dart pub get && cd ../app && flutter pub get
```

### 2. Set your API key

```bash
export GEMINI_API_KEY=<your-key>
```

The `genkit_google_genai` plugin checks both `GEMINI_API_KEY` and `GOOGLE_API_KEY` automatically — either works.

### 3. Generate schema code (after cloning or modifying @Schema classes)

```bash
dart run build_runner build --delete-conflicting-outputs
```

This generates `trip_schemas.g.dart` from the `@Schema()` annotations.

### 4. Run everything

```bash
melos-rs run dev    # starts server + Flutter app together
```

Or run them separately in two terminals:

```bash
melos-rs run serve  # terminal 1: backend at http://localhost:8080
melos-rs run app    # terminal 2: Flutter app in Chrome
```

The app has two tabs:
- **Chat** — free-form conversation with Gemini via the remote model proxy
- **Trip Planner** — pick a destination and trip length, and the server's `planTrip` flow calls the `fetchWeather` and `searchImage` tools, generates a day-by-day itinerary with embedded images of landmarks and local dishes, and renders it with a pastel scrapbook aesthetic (scotch-tape framed images, shadow effects, warm paper gradients)

## Genkit Developer UI

![Genkit Developer UI](screenshots/genkit-ui.png)

For interactive prompt testing and trace inspection:

```bash
melos-rs run serve-ui
# Dev UI at http://localhost:4000
```

Install the Genkit CLI if you don't have it:

```bash
npm install -g genkit-cli
```

## Project Structure

```
genkit-demo/
├── pubspec.yaml                          # melos-rs workspace root
├── packages/
│   ├── server/                           # Dart backend
│   │   ├── bin/server.dart               # Model proxy + planTrip flow + fetchWeather/searchImage tools
│   │   │                                 # + image cache, URL rewriter, image store/proxy endpoints
│   │   ├── lib/schemas/
│   │   │   ├── trip_schemas.dart         # @Schema() definitions (TripRequest, WeatherQuery, WeatherInfo,
│   │   │   │                             #   ImageQuery, ImageResult)
│   │   │   └── trip_schemas.g.dart       # Generated (gitignored — run build_runner to regenerate)
│   │   └── pubspec.yaml
│   └── app/                              # Flutter frontend
│       ├── lib/
│       │   ├── main.dart                 # Chat screen + app shell + scotch-tape image widgets
│       │   ├── trip_planner_screen.dart  # Trip planner UI + itinerary image widgets
│       │   ├── theme.dart               # Pastel sketchbook theme (Palette, PaperBackground, fonts)
│       │   └── syntax_highlight.dart    # Syntax highlighting builder for fenced code blocks
│       └── pubspec.yaml
└── docs/
    └── rationale/
        ├── 0001_tech_stack.md            # Why Genkit Dart, shelf, melos-rs, schemantic
        ├── 0002_genkit_flows_and_tool_calling.md  # API discoveries, gotchas, Model vs ModelRef
        └── 0003_image_search_and_cross_origin_caching.md  # Wikipedia API, server-side caching, CanvasKit fix
```

## Tech Stack

| Layer | Package | Role |
|---|---|---|
| AI framework | `genkit` | Core SDK — flows, tools, remote models, client SDK |
| Model plugin | `genkit_google_genai` | Google AI (Gemini) provider |
| Server | `genkit_shelf` + `shelf_router` | Expose models/flows as HTTP endpoints |
| Schemas | `schemantic` | Type-safe data classes with `@Schema()` + code gen |
| Frontend | Flutter + `genkit` client | Chat UI + Trip Planner with remote model/action |
| Workspace | `melos-rs` | Monorepo management |

## Workspace Commands

| Command | Description |
|---|---|
| `melos-rs bs` | Bootstrap all packages (pub get) |
| `melos-rs run dev` | Start server + Flutter app together |
| `melos-rs run serve` | Start the backend server only |
| `melos-rs run app` | Run the Flutter app only |
| `melos-rs run serve-ui` | Server with Genkit Developer UI |
| `melos-rs run analyze` | Run `dart analyze` across all packages |
| `melos-rs run format` | Run `dart format` across all packages |

## Architecture Decisions

Design rationale is documented as lightweight ADRs in `docs/rationale/`:

| ADR | Topic |
|---|---|
| [0001](docs/rationale/0001_tech_stack.md) | Tech stack selection — why Genkit Dart, shelf, melos-rs, schemantic |
| [0002](docs/rationale/0002_genkit_flows_and_tool_calling.md) | Flows and tool calling — API details, Model vs ModelRef, defineRemoteAction, gotchas |
| [0003](docs/rationale/0003_image_search_and_cross_origin_caching.md) | Image search — Wikipedia API, server-side caching, CanvasKit cross-origin fix, scrapbook UI |

## Next Steps

- Add **streaming** with `ai.generateStream()` for real-time token-by-token responses
- Add **structured output** with `outputSchema` on `ai.generate()` for typed day-by-day plans
- Add **multi-turn chat history** to maintain conversation context
- Parallelize image fetching in `_rewriteImageUrls()` to reduce post-processing latency
- Add **Anthropic/OpenAI** providers via `genkit_anthropic` / `genkit_openai`
- Add **unit tests** for flows and tools

## Resources

- [Genkit Dart quickstart](https://genkit.dev/docs/dart/get-started/)
- [Announcing Genkit Dart (blog)](https://blog.dart.dev/announcing-genkit-dart-build-full-stack-ai-apps-with-dart-and-flutter-2a5c90a27aab)
- [genkit on pub.dev](https://pub.dev/packages/genkit)
- [Genkit Discord](https://discord.gg/qXt5zzQKpc)

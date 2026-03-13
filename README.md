# Genkit Dart Demo

A full-stack AI chat app built with [Genkit Dart](https://genkit.dev/docs/dart/get-started/) — Google's open-source AI framework for Dart and Flutter.

```
┌──────────────────────┐        ┌───────────────────────┐
│   Flutter App        │  POST  │   Dart Server         │
│   (packages/app)     │───────▶│   (packages/server)   │
│                      │        │                       │
│  defineRemoteModel() │  :8080 │  shelfHandler(model)  │
│  ai.generate()       │◀───────│  contextProvider auth │
└──────────────────────┘        └───────┬───────────────┘
                                        │
                                        ▼
                                 ┌───────────────┐
                                 │  Gemini API   │
                                 │  (Google AI)  │
                                 └───────────────┘
```

## What This Demonstrates

- **Remote model proxy** — backend holds API keys, Flutter app uses `defineRemoteModel()` to call Gemini through the server
- **genkit_shelf** — expose a Genkit model as an HTTP endpoint with one `shelfHandler()` call
- **Genkit client SDK** — Flutter app uses `ai.generate()` against the remote model as if it were local
- **melos-rs monorepo** — two packages managed in a single workspace

## Prerequisites

- **Dart SDK** ≥ 3.10
- **Flutter** ≥ 3.41
- **Gemini API key** — get one free at [aistudio.google.com/apikey](https://aistudio.google.com/apikey)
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

### 3. Run everything

```bash
melos-rs run dev    # starts server + Flutter app together
```

Or run them separately in two terminals:

```bash
melos-rs run serve  # terminal 1: backend at http://localhost:8080
melos-rs run app    # terminal 2: Flutter app
```

Type a message and hit send — the app calls the server, which proxies to Gemini and returns the response.

## Genkit Developer UI

For interactive prompt testing and trace inspection:

```bash
melos-rs run serve-ui
# Dev UI at http://localhost:4000
```

Install the Genkit CLI if you don't have it:

```bash
curl -sL cli.genkit.dev | bash
```

## Project Structure

```
genkit-demo/
├── pubspec.yaml              # melos-rs workspace root
├── packages/
│   ├── server/               # Dart backend
│   │   ├── bin/server.dart   # Gemini model proxy (shelf + genkit_shelf)
│   │   └── pubspec.yaml
│   └── app/                  # Flutter frontend
│       ├── lib/main.dart     # Chat UI with defineRemoteModel
│       └── pubspec.yaml
└── docs/
    └── rationale/
        └── 0001_tech_stack.md
```

## Tech Stack

| Layer | Package | Role |
|---|---|---|
| AI framework | `genkit` | Core SDK — flows, tools, remote models, client SDK |
| Model plugin | `genkit_google_genai` | Google AI (Gemini) provider |
| Server | `genkit_shelf` + `shelf_router` | Expose models/flows as HTTP endpoints |
| Frontend | Flutter + `genkit` client | Chat UI with `defineRemoteModel()` |
| Schemas | `schemantic` | Type-safe data classes with `@Schema()` + code gen |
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

## Next Steps

- Add type-safe **flows** with `ai.defineFlow()` and `schemantic` schemas
- Add **tool calling** with `ai.defineTool()` for model-callable functions
- Add **streaming** with `ai.generateStream()` for real-time responses
- Add **Anthropic/OpenAI** providers via `genkit_anthropic` / `genkit_openai`
- Call backend flows from Flutter via `defineRemoteAction()`

## Resources

- [Genkit Dart quickstart](https://genkit.dev/docs/dart/get-started/)
- [Announcing Genkit Dart (blog)](https://blog.dart.dev/announcing-genkit-dart-build-full-stack-ai-apps-with-dart-and-flutter-2a5c90a27aab)
- [genkit on pub.dev](https://pub.dev/packages/genkit)
- [Genkit Discord](https://discord.gg/qXt5zzQKpc)

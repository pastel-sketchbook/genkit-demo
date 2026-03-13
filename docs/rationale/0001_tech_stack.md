# 0001 — Tech Stack Rationale

**Status:** Accepted  
**Date:** 2026-03-13

## Context

We need a demo application to explore Google's newly released **Genkit Dart** framework — an open-source AI SDK that brings model-agnostic generation, type-safe flows, tool calling, and structured output to Dart and Flutter. The demo should showcase a realistic full-stack architecture: a backend that securely proxies LLM requests and a Flutter frontend that consumes them.

## Decision

### Framework: Genkit Dart (preview)

Genkit Dart was chosen as the core AI framework because:

- **Model-agnostic API** — supports Google (Gemini), Anthropic (Claude), and OpenAI out of the box via plugins. No vendor lock-in; switching providers is a one-line change.
- **Dart-native** — unlike wrapping REST APIs manually, Genkit provides first-class Dart abstractions (`Genkit`, `Model`, flows, tools) with strong typing throughout.
- **Full-stack story** — the same `genkit` package works on the backend (flows, tools, model hosting) and in Flutter (remote models, remote actions), enabling shared schemas and end-to-end type safety.
- **Developer UI** — the bundled localhost UI (`genkit start`) enables interactive prompt testing, trace inspection, and flow debugging without building custom tooling.

### Backend: genkit_shelf + shelf_router

- **genkit_shelf** exposes Genkit models and flows as HTTP endpoints with a single `shelfHandler()` call. No boilerplate serialization or routing glue.
- **shelf / shelf_router** is the standard Dart HTTP server stack — minimal, composable, and well-understood in the Dart ecosystem.
- The backend acts as a **remote model proxy**: it holds the API key server-side and forwards requests to the model provider with custom authorization logic via `contextProvider`.

### Frontend: Flutter + genkit client SDK

- **Flutter** gives us cross-platform reach (iOS, Android, web) from a single codebase.
- The `genkit` package includes a **client SDK** (`package:genkit/genkit.dart`) with `defineRemoteModel` that connects to the backend proxy transparently — the Flutter app calls `ai.generate()` as if the model were local.
- No raw HTTP calls, no manual JSON serialization — the SDK handles the Genkit wire protocol.

### Schema Generation: schemantic

- **schemantic** (`@Schema()` annotations + `build_runner`) generates strongly-typed data classes with built-in `toJson`, `fromJson`, and runtime JSON Schema validation.
- Shared between backend flows and Flutter remote actions for end-to-end type safety.
- Eliminates the class of bugs where frontend and backend disagree on request/response shapes.

### Model Provider: Google AI (Gemini)

- **genkit_google_genai** is the primary model plugin. Gemini offers a generous free tier and doesn't require a credit card, making it ideal for demos.
- The plugin system means we can add `genkit_anthropic` or `genkit_openai` later without changing application logic.

### Workspace: melos-rs monorepo

- **melos-rs** manages the monorepo with two packages (`packages/server`, `packages/app`) under a single workspace defined in `pubspec.yaml`.
- Enables workspace-wide commands: `melos-rs exec -- dart analyze .`, `melos-rs bs` for bootstrapping, and filtered execution via `--scope`.
- Keeps server and app dependencies isolated (server needs `genkit_shelf`, `genkit_google_genai`; app only needs `genkit` + Flutter) while sharing the same repo for co-development.

## Architecture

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

## Alternatives Considered

| Alternative | Why Not |
|---|---|
| **Direct Gemini REST API** | No type safety, no flow abstraction, no tool calling support, manual HTTP client code. Genkit provides all of this out of the box. |
| **langchain_dart** | Community package, less integrated with Google's ecosystem. Genkit is Google's official AI SDK for Dart with dedicated DevUI tooling. |
| **All-in-Flutter (no server)** | Requires embedding API keys in the client — unacceptable for anything beyond prototyping. The proxy pattern keeps keys server-side. |
| **Separate repos for server/app** | Adds friction for co-development. A monorepo with melos-rs keeps things cohesive while maintaining dependency isolation. |
| **dart_frog / serverpod** | Heavier server frameworks. shelf is sufficient for proxying model requests and aligns with genkit_shelf's built-in support. |

## Consequences

- **Positive:** Unified Dart stack end-to-end, type-safe AI interactions, easy provider switching, interactive debugging via DevUI.
- **Negative:** Genkit Dart is in preview — APIs may change. schemantic requires a `build_runner` step after schema changes.
- **Risks:** Preview packages may have breaking changes. Mitigated by pinning versions in `pubspec.yaml`.

# Repository Guidelines

## Project Structure

This repository contains three application areas:

- `TheaterApi/` is the ASP.NET Core API. Its xUnit tests are in `TheaterApi/TheaterApi.Tests/`, and API documentation is in `TheaterApi/docs/`.
- `frontend/` is the Vue 3 patron interface.
- `admin/` is the Vue 3 administration interface.

The web apps keep application code in `src/` and static assets in `public/`. Each has its own `package.json` and Bun lockfile. Follow `TheaterApi/AGENTS.md` for API-specific guidance.

## Build, Test, and Development

Run API commands from `TheaterApi/`:

```sh
dotnet build
dotnet test
dotnet run
```

These build the API, run its test suite, and start it locally. Some integration tests use PostgreSQL Testcontainers and the Firestore emulator, so Docker and the emulator are required for those tests. Run migrations or seed data only against an intended development database.

For either web app, run commands from its directory (for example, `cd frontend`):

```sh
bun install
bun run dev       # Start the Vite development server
bun run build     # Type-check and create a production build
bun run lint      # Run Oxlint and ESLint (may autofix)
bun run format    # Format src/ with Prettier
```

Repeat these commands from `admin/` when working on the administration interface.

## Coding Style and Naming

Follow each web app's `.editorconfig`: UTF-8, LF line endings, two-space indentation, and no trailing whitespace. Use Vue single-file components and TypeScript, with names that describe each component or module's purpose. Follow existing C# conventions; keep HTTP handling in controllers and business logic in services. Use `decimal` for money and UTC-aware timestamps.

## Testing

API tests use xUnit and are grouped by feature or infrastructure under `TheaterApi/TheaterApi.Tests/`. Name tests for the behavior they verify, and run `dotnet test` for API changes. The web apps have no dedicated test script; run `bun run build` and `bun run lint` in the app you changed.

## Commits and Pull Requests

Recent commits use short, imperative summaries, often naming the feature (for example, `Implement Phase 8 Firestore log sink`). Keep commits focused. Pull requests should summarize the change, note tests and configuration or migration effects, link related issues when available, and include screenshots for UI changes.

## Security and Configuration

Do not commit credentials, service-account files, JWT keys, passwords, or real connection strings. Use .NET User Secrets or environment variables for API configuration. Keep frontend environment files free of secrets exposed to browser code.

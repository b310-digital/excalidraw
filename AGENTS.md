# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Project Overview

This is a fork of Excalidraw that removes Firebase dependencies and adds support for custom backend storage. The project is a pnpm monorepo with multiple packages and a demo app, built with React, TypeScript, and Vite.

**Important**: This fork's key architectural difference from upstream Excalidraw is the pluggable storage backend system that allows HTTP-based storage instead of requiring Firebase.

## Privacy: No External Live Requests (kits branch)

For privacy reasons, the kits branch allows no live dependency on external services and no request from the browser to a third party. The app must run entirely on its own infrastructure: the static bundle, the storage backend and the collaboration server. The branch therefore disables or removes upstream features that load from or report to other hosts:

- Google Fonts: the font resolver (`excalidraw-app/data/googleFonts.tsx`) is removed, so `<Excalidraw>` gets no `fontProviders`. The `preconnect` links to `fonts.googleapis.com` and `fonts.gstatic.com` in `excalidraw-app/index.html` stay commented out. Fonts ship with the bundle.
- AI features: `aiEnabled={false}` in `excalidraw-app/App.tsx`.
- Excalidraw+: the promo banner and the Excalidraw+ commands are removed. The overwrite dialog offers the Excalidraw+ export only when `VITE_APP_PLUS_LP` is set.
- Library publishing: the "Publish" entry in the library menu and its dialog are removed, because the form sent the library and the author's details to an Excalidraw cloud function.
- Social links: the X, Discord and YouTube links are removed, also from the help dialog. The Brave warning names Discord without a link, so that the translations stay as upstream ships them. GitHub links, including the issue links on the crash screen and in the Brave warning, point to `kitsteam/excalidraw`.
- Excalidraw+ redirect: the script in `excalidraw-app/index.html` that redirected to `app.excalidraw.com` is removed, and the encryption icon links nowhere.
- Sentry: `build:app:docker` builds with `VITE_APP_DISABLE_SENTRY=true`.
- Firebase: not installed, see the storage backend section below.
- Vercel: the branch has no `vercel.json`. A release builds a Docker image and publishes it to `ghcr.io` (`.github/workflows/release.yml`). The workflows contact GitHub, Docker Hub, the npm registry and the pinned Syft image only.

When merging upstream, check new code for requests to other hosts, such as `fetch`, `<link>`, `<script>`, `import()` from a URL, font or image CDNs, analytics and telemetry. Disable or remove each one. Never add a dependency that loads code or data from a third-party host at runtime.

## Monorepo Structure

```
excalidraw-app/         # Demo application with collaboration features
packages/
  excalidraw/           # Core drawing engine (published as @excalidraw/excalidraw)
  utils/                # Shared utilities
  math/                 # Mathematical operations and geometry
examples/               # Integration examples
```

## Development Commands

**Always use pnpm, not npm or yarn** - this is a pnpm workspace monorepo.

```bash
# Install dependencies
pnpm install

# Start development server (runs with HTTPS on port 3000)
pnpm start

# Build for production (Docker)
pnpm build:app:docker

# Build the core package
pnpm build:packages

# Testing
pnpm test              # Run tests in watch mode
pnpm test:all          # Run all tests (typecheck, linting, tests)
pnpm test:app          # Run Vitest tests only
pnpm test:coverage     # Run tests with coverage report
pnpm test:ui           # Run tests with Vitest UI
pnpm test:update       # Update test snapshots

# Linting and formatting
pnpm test:code         # ESLint check
pnpm test:other        # Prettier check
pnpm fix               # Auto-fix formatting and linting issues
pnpm fix:code          # Auto-fix ESLint issues
pnpm fix:other         # Auto-fix Prettier issues

# Type checking
pnpm test:typecheck    # Run TypeScript type checking

# Cleanup
pnpm rm:build          # Remove all build artifacts
pnpm rm:node_modules   # Remove all node_modules
pnpm clean-install     # Clean install (removes node_modules and reinstalls)
```

## Docker Setup

The application runs in Docker containers with the following services:

- **excalidraw** (port 3000): Main app running Vite dev server with HTTPS
- **excalidraw-storage-backend** (port 8080): HTTP storage backend (PostgreSQL-backed)
- **excalidraw-room** (port 5001): WebSocket server for real-time collaboration
- **postgres** (port 5432): Database for storage backend

### Important Docker Notes

- The dev server runs with **HTTPS** (via `basicSsl()` plugin in `vite.config.mts`)
- Access the app at `https://localhost:3000` (not `http://`)
- Self-signed certificate warnings are expected in development
- The Vite server binds to `0.0.0.0` (`host: true` in config) to work in containers

### Environment Configuration

Copy `.env.development` or `.env.production` to `.env` and configure:

```bash
VITE_APP_STORAGE_BACKEND=http                          # Backend type: "http" (firebase is stubbed)
VITE_APP_HTTP_STORAGE_BACKEND_URL=http://localhost:8080 # REST API URL for HTTP backend
VITE_APP_WS_SERVER_URL=http://localhost:5001           # WebSocket server for collaboration
```

## Architecture Overview

### Storage Backend System (Key Fork Feature)

The pluggable storage backend system is the main architectural difference from upstream Excalidraw:

- **StorageBackend interface** (`excalidraw-app/data/StorageBackend.ts`): Defines the contract
- **HTTP Backend** (`excalidraw-app/data/httpStorage.ts`): REST API implementation
- **Firebase Backend** (`excalidraw-app/data/firebase.ts`): Upstream code, kept unchanged for clean merges. The `firebase` package is not installed; its imports resolve to `excalidraw-app/firebase-stub/`, which throws
- **Backend selection** (`excalidraw-app/data/config.ts`): Routes to backend via `VITE_APP_STORAGE_BACKEND` env var

All backends implement the same interface for:

- Scene storage (encrypted JSON with elements)
- File/image storage (binary data)
- Scene loading and sharing

### Collaboration System

Real-time collaboration uses Socket.IO with end-to-end encryption:

- **Portal** class (`excalidraw-app/collab/Portal.tsx`): Manages WebSocket connections and encrypted broadcasting
- **Collab** component (`excalidraw-app/collab/Collab.tsx`): Handles collaboration state, user tracking, scene synchronization
- Messages encrypted via `encryptData()` before transmission through `WS_EVENTS.SERVER`
- Scene reconciliation via `reconcileElements()` merges remote changes without data loss

**Important**: Collaboration requires HTTPS or localhost due to browser security requirements for encryption APIs.

### Element System

- **ExcalidrawElement** types represent all drawable objects (rectangle, ellipse, diamond, arrow, line, freedraw, text, image)
- **Never mutate elements directly** - always use `newElementWith()` for immutability
- **Scene versioning** via `getSceneVersion()` enables change detection for synchronization
- **Reconciliation** (`reconcileElements()`) merges local and remote changes

### State Management

- **Jotai** atoms for global state (collaboration, app state)
- **LocalData** class (`excalidraw-app/data/LocalData.ts`): IndexedDB persistence
- **AppState vs UIAppState**: Persistent state vs transient UI state

### File Handling

- **FileManager** (`excalidraw-app/data/FileManager.ts`): Handles binary file uploads/downloads
- Files stored separately from scene data for performance
- **BinaryFileData** includes dataURL, mimeType, and metadata

## Testing

### Test Setup

- **Vitest** with jsdom environment
- **Test utilities**: `packages/excalidraw/tests/test-utils.ts`
- **Helper classes**: `API`, `Keyboard`, `Pointer`, `UI` for simulating interactions
- **Snapshot testing** for element state verification
- **Canvas mocking** via `vitest-canvas-mock`

### Test Patterns

```typescript
// Use checkpoint() in regression tests for detailed snapshots
import { render, checkpoint } from "./test-utils";

// Mock browser APIs in setupTests.ts if missing
// Canvas operations automatically mocked
```

### Running Specific Tests

```bash
# Run tests matching pattern
pnpm test <pattern>

# Run specific test file
pnpm test packages/excalidraw/components/App.test.tsx

# Update snapshots after intentional changes
pnpm test:update
```

## Common Development Tasks

### Adding a New Storage Backend

1. Create a new file implementing `StorageBackend` interface
2. Add to `storageBackends` Map in `excalidraw-app/data/config.ts`
3. Add environment variable for backend URL if needed
4. Update `.env.development` and `.env.production` examples

### Working with Collaboration Features

1. Ensure HTTPS is enabled (already configured in dev)
2. Check WebSocket connection in browser dev tools (Network → WS)
3. Debug encryption/decryption in `Portal._broadcastSocketData()`
4. Monitor scene reconciliation in `Collab._reconcileElements()`
5. Verify storage backend selection in `getStorageBackend()`

### Extending Element Types

1. Add type to `ExcalidrawElementType` union in `packages/excalidraw/element/types.ts`
2. Implement rendering in `packages/excalidraw/renderer/` directory
3. Add creation logic in element-specific files
4. Update tests with new element patterns
5. Ensure immutability using `newElementWith()`

## Build System

### Vite Configuration

- Main config: `excalidraw-app/vite.config.mts`
- **HTTPS enabled** via `@vitejs/plugin-basic-ssl` for collaboration
- Port 3000 by default (configurable via `VITE_APP_PORT`)
- Host binds to `0.0.0.0` (`host: true`) for Docker compatibility
- Path aliases resolve to local packages for monorepo development

### Package Build Scripts

Each package has standardized scripts:

- `build:esm` - Build ES modules
- `build:dev` - Development build with sourcemaps
- `build:prod` - Production build, minified

## Performance Considerations

- **Scene rendering** optimized via static/interactive canvas split
- **Throttled operations**: `queueBroadcastAllElements()`, storage saves
- **Lazy loading** for collaboration features and heavy dependencies
- **Asset optimization** via Vite plugins for fonts and code splitting

## Localization

- Translations via `i18n.ts` with `t()` function
- Locale files in `packages/excalidraw/locales/`
- Dynamic loading based on browser language
- Coverage reports: `pnpm locales-coverage`

## Key Files to Know

- `excalidraw-app/App.tsx` - Main application entry
- `packages/excalidraw/index.tsx` - Core package entry
- `excalidraw-app/data/config.ts` - Storage backend configuration
- `excalidraw-app/collab/Collab.tsx` - Collaboration orchestrator
- `excalidraw-app/collab/Portal.tsx` - WebSocket communication
- `packages/excalidraw/data/reconcile.ts` - Conflict resolution logic
- `packages/excalidraw/element/mutateElement.ts` - Element mutation helpers
- `setupTests.ts` - Test environment configuration

## Git Workflow

- Main branch: `master`
- Husky pre-commit hooks run linting and formatting
- lint-staged ensures only staged files are checked

## Guidelines

- For new DOM/browser API usage, use `app.ownerDocument` and `app.ownerWindow` instead of globals; without `app`, derive them from the mounted node's `ownerDocument` and its `defaultView`.
- When overriding properties of an existing type, prefer `Merge<Base, Overrides>` from `@excalidraw/common/utility-types` over `Omit<Base, keyof Overrides> & Overrides`.

# Crowdin (translations)

Crowdin is the source of truth for `packages/excalidraw/locales/*.json` (except `en.json`). The GitHub integration reads `en.json` from `master` (Crowdin branch `master`, hence `-b master` on every CLI command) and pushes translations to `l10n_master`; edits committed straight to locale files are overwritten on its next sync.

Workflow for changing translations:

1. Check out `l10n_master` and pull. Older locale files would be imported as extra translations and can override translators' newer fixes.
2. Edit the locale JSON files; keep `{{placeholders}}` and tags intact.
3. Upload each edited language: `crowdin upload translations -b master -l <lang> --import-eq-suggestions --preserve-hierarchy`.
   - `--preserve-hierarchy` is required: without it the CLI looks for `en.json` at the root of the Crowdin branch and fails ("Source file … does not exist"), even though `--dryrun` passes.
   - `-l` takes one language (repeated flags keep only the last); without it, every language is uploaded.
   - `--import-eq-suggestions` keeps translations identical to the English source (key names like `Ctrl`, `Tab`, product names); otherwise Crowdin skips them as untranslated.
   - Uploads land as unapproved suggestions. A string with an approved translation keeps exporting the approved one, so changing an approved translation also needs an approval (Crowdin editor, or the API: add the translation, then `POST /approvals`).
4. Sync back: `crowdin download -b master` in the same checkout. The output matches the integration's files byte for byte, so its next sync finds nothing to push.
5. Check `git diff`: the edited files should match your edits exactly (a mismatch means Crowdin still exports another translation). Commit and push to `l10n_master`; CI recomputes `percentages.json`.

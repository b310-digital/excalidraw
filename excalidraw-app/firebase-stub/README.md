# Firebase stub

This fork stores scenes and files through the HTTP storage backend (`VITE_APP_STORAGE_BACKEND=http`) and does not ship the `firebase` npm package.

The upstream files that import Firebase (`data/firebase.ts`, `components/ExportToExcalidrawPlus.tsx`) stay unchanged, so merges from upstream apply without conflicts. The imports `firebase/app`, `firebase/firestore` and `firebase/storage` resolve to the files in this folder instead. Every function here throws.

The aliases live in three places:

- `tsconfig.json` (`paths`)
- `excalidraw-app/vite.config.mts` (`resolve.alias`)
- `vitest.config.mts` (`resolve.alias`)

When an upstream merge imports a Firebase function that is missing here, `yarn test:typecheck` fails. Add the function to the matching file.

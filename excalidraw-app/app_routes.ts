/**
 * Paths, besides `/`, that the app is served on.
 *
 * Adding a path here lets the service worker serve the cached app for it
 * (see `navigateFallbackAllowlist` in vite.config.mts). nginx serves
 * index.html for every path (docker/default.conf.template), and
 * react-router-dom picks the page in the browser.
 */
export const APP_ROUTES = {
  kitsApp: "/app",
  excalidrawPlusExport: "/excalidraw-plus-export",
} as const;

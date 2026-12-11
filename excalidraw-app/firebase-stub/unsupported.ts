/** Thrown by every stubbed Firebase function, see README.md in this folder. */
export const unsupported = (): never => {
  throw new Error(
    "Firebase is not part of this fork. Set VITE_APP_STORAGE_BACKEND=http.",
  );
};

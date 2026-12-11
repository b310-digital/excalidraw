import { unsupported } from "./unsupported";

export type FirebaseApp = { readonly name: string };

export const initializeApp = (_config: Record<string, any>): FirebaseApp =>
  unsupported();

import { unsupported } from "./unsupported";

import type { FirebaseApp } from "./app";

export type FirebaseStorage = { readonly type: "storage" };
export type StorageReference = { readonly fullPath: string };
export type UploadMetadata = Record<string, any>;

export const getStorage = (_app: FirebaseApp): FirebaseStorage => unsupported();

export const ref = (
  _storage: FirebaseStorage,
  _path: string,
): StorageReference => unsupported();

export const uploadBytes = (
  _ref: StorageReference,
  _data: Blob | Uint8Array | ArrayBuffer,
  _metadata?: UploadMetadata,
): Promise<unknown> => unsupported();

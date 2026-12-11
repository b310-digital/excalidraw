import { unsupported } from "./unsupported";

import type { FirebaseApp } from "./app";

export type Firestore = { readonly type: "firestore" };
export type DocumentReference = { readonly id: string };
export type DocumentSnapshot = {
  exists(): boolean;
  data(): unknown;
};
export type Transaction = {
  get(ref: DocumentReference): Promise<DocumentSnapshot>;
  set(ref: DocumentReference, data: unknown): Transaction;
  update(ref: DocumentReference, data: unknown): Transaction;
};

export class Bytes {
  static fromUint8Array(_array: Uint8Array): Bytes {
    return unsupported();
  }

  toUint8Array(): Uint8Array {
    return unsupported();
  }
}

export const getFirestore = (_app: FirebaseApp): Firestore => unsupported();

export const doc = (
  _firestore: Firestore,
  ..._path: string[]
): DocumentReference => unsupported();

export const getDoc = (_ref: DocumentReference): Promise<DocumentSnapshot> =>
  unsupported();

export const runTransaction = <T>(
  _firestore: Firestore,
  _update: (transaction: Transaction) => Promise<T>,
): Promise<T> => unsupported();

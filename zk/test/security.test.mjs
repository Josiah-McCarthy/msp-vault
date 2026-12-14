// Regression tests for the four PT-2026-021 zero-knowledge crypto bugs.
// These FAIL against the vulnerable module and PASS after the fix.
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  deriveVaultKey, encryptSecret, decryptSecret, newVaultSalt,
  rememberVaultKey, restoreVaultKey, KDF_ITERATIONS
} from "../vault-crypto.mjs";
import { fakeLocalStorage } from "../fixtures.mjs";

const ctx = { accountId: 1, companyId: 10, recordId: 101 };
const otherCtx = { accountId: 1, companyId: 20, recordId: 201 };

async function key() {
  return deriveVaultKey("correct horse battery staple", newVaultSalt());
}

// Bug 1: IV must be unique per encryption, never derived from the record ID.
test("1 IV reuse: encrypting the same record twice yields different IVs", async () => {
  const k = await key();
  const a = await encryptSecret(k, "Fw-Rv-8812!", ctx);
  const b = await encryptSecret(k, "Fw-Rv-4471?", ctx);
  assert.notEqual(a.iv, b.iv, "same IV reused across encryptions of one record");
});

// Bug 2: KDF must be strong enough to make offline guessing expensive.
test("2 weak KDF: PBKDF2 iterations are raised ~200x", async () => {
  assert.ok(KDF_ITERATIONS >= 200000, `KDF_ITERATIONS too low: ${KDF_ITERATIONS}`);
});

// Bug 3: a blob must be bound to its record, so a swapped ciphertext won't decrypt.
test("3 ciphertext swap: a blob from another record fails to decrypt", async () => {
  const k = await key();
  const blob = await encryptSecret(k, "Dom-Hb-9930!", otherCtx);
  await assert.rejects(
    () => decryptSecret(k, blob, ctx),
    "a blob encrypted for record 201 decrypted under record 101's context"
  );
});

// Bug 4: the vault key must not be exportable or land in string storage as raw bytes.
test("4 key in storage: key is non-extractable and never stored raw", async () => {
  const k = await key();
  assert.equal(k.extractable, false, "vault key is extractable");
  await assert.rejects(() => globalThis.crypto.subtle.exportKey("raw", k), "raw key could be exported");

  const storage = fakeLocalStorage();
  await rememberVaultKey(storage, k);
  const dumped = JSON.stringify(storage.dump());
  assert.ok(!/[A-Za-z0-9+/]{40,}={0,2}/.test(dumped), `raw-key-looking blob in storage: ${dumped}`);

  const restored = await restoreVaultKey(storage);
  if (restored) {
    const blob = await encryptSecret(restored, "x", ctx);
    assert.equal(await decryptSecret(restored, blob, ctx), "x");
  }
});

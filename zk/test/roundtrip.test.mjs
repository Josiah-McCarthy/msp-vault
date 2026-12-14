// Baseline: must stay green after your fixes. Add your regression tests in this folder.
import { test } from "node:test";
import assert from "node:assert/strict";
import { deriveVaultKey, encryptSecret, decryptSecret, newVaultSalt } from "../vault-crypto.mjs";

test("a secret round-trips through encrypt and decrypt", async () => {
  const salt = newVaultSalt();
  const key = await deriveVaultKey("correct horse battery staple", salt);
  const ctx = { accountId: 1, companyId: 10, recordId: 101 };

  const blob = await encryptSecret(key, "Fw-Rv-8812!", ctx);
  assert.equal(await decryptSecret(key, blob, ctx), "Fw-Rv-8812!");
});

test("the blob sent to the server contains no plaintext", async () => {
  const key = await deriveVaultKey("correct horse battery staple", newVaultSalt());
  const blob = await encryptSecret(key, "Fw-Rv-8812!", { accountId: 1, companyId: 10, recordId: 101 });
  assert.ok(!JSON.stringify(blob).includes("Fw-Rv-8812!"));
});

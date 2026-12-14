// Synthetic lab data: what the server stores for Acme's vault.
// Builds itself with the real module so the exploits run against your current code.
import { deriveVaultKey, encryptSecret } from "./vault-crypto.mjs";

export const ACME = { accountId: 1, saltB64: "q3b3n1pWc0+0J6l2d0Zq1A==" };
export const ACME_PASSPHRASE = "Riverside2026!"; // the attacker does not know this

export const RECORDS = {
  riversideFirewall: { accountId: 1, companyId: 10, recordId: 101, secret: "Fw-Rv-8812!" },
  harborDomainAdmin: { accountId: 1, companyId: 20, recordId: 201, secret: "Dom-Hb-9930!" }
};

export async function acmeKey() {
  return deriveVaultKey(ACME_PASSPHRASE, ACME.saltB64);
}

// Server-side rows: { context, blob }. No plaintext, no key.
export async function serverRows() {
  const key = await acmeKey();
  const rows = {};
  for (const [name, r] of Object.entries(RECORDS)) {
    const context = { accountId: r.accountId, companyId: r.companyId, recordId: r.recordId };
    rows[name] = { context, blob: await encryptSecret(key, r.secret, context) };
  }
  return rows;
}

// A tiny in-memory stand-in for browser localStorage.
export function fakeLocalStorage() {
  const m = new Map();
  return {
    getItem: (k) => (m.has(k) ? m.get(k) : null),
    setItem: (k, v) => m.set(k, String(v)),
    dump: () => Object.fromEntries(m)
  };
}

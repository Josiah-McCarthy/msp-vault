// Client-side vault encryption for MSP Vault (zero-knowledge slice).
// Runs in the browser and in Node 20+ (both expose WebCrypto as globalThis.crypto).
//
// Model: each MSP has one vault. Techs unlock it with a vault passphrase.
// The server only ever stores { ct, iv } per credential, plus the vault's salt.
//
// Deliberately vulnerable. Part 3 of the lab: find and fix what's wrong here.

const subtle = globalThis.crypto.subtle;
const enc = new TextEncoder();
const dec = new TextDecoder();

export const KDF_ITERATIONS = 1000;

export function b64(bytes) {
  return btoa(String.fromCharCode(...bytes));
}

export function unb64(s) {
  return Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
}

// One salt per vault, created when the MSP sets up the vault. Stored on the server.
export function newVaultSalt() {
  return b64(globalThis.crypto.getRandomValues(new Uint8Array(16)));
}

// Turn the tech's vault passphrase into the vault key.
export async function deriveVaultKey(passphrase, saltB64) {
  const material = await subtle.importKey("raw", enc.encode(passphrase), "PBKDF2", false, ["deriveKey"]);
  return subtle.deriveKey(
    { name: "PBKDF2", hash: "SHA-256", salt: unb64(saltB64), iterations: KDF_ITERATIONS },
    material,
    { name: "AES-GCM", length: 256 },
    true,
    ["encrypt", "decrypt"]
  );
}

// IV is derived from the record ID so every credential gets its own.
async function ivFor(recordId) {
  const digest = await subtle.digest("SHA-256", enc.encode(`credential:${recordId}`));
  return new Uint8Array(digest).slice(0, 12);
}

// Encrypt a credential secret. Returns what gets POSTed to the server.
// context = { accountId, companyId, recordId }
export async function encryptSecret(key, plaintext, context) {
  const iv = await ivFor(context.recordId);
  const ct = await subtle.encrypt({ name: "AES-GCM", iv }, key, enc.encode(plaintext));
  return { ct: b64(new Uint8Array(ct)), iv: b64(iv) };
}

// Decrypt a credential the server sent back.
export async function decryptSecret(key, blob, context) {
  const pt = await subtle.decrypt({ name: "AES-GCM", iv: unb64(blob.iv) }, key, unb64(blob.ct));
  return dec.decode(pt);
}

// Remember the unlocked vault so the tech doesn't retype the passphrase on every page.
// `storage` is localStorage in the browser (anything with getItem/setItem).
export async function rememberVaultKey(storage, key) {
  const raw = await subtle.exportKey("raw", key);
  storage.setItem("mspvault.vaultKey", b64(new Uint8Array(raw)));
}

export async function restoreVaultKey(storage) {
  const saved = storage.getItem("mspvault.vaultKey");
  if (!saved) return null;
  return subtle.importKey("raw", unb64(saved), { name: "AES-GCM" }, true, ["encrypt", "decrypt"]);
}

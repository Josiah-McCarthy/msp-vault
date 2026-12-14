// Client-side vault encryption for MSP Vault (zero-knowledge slice).
// Runs in the browser and in Node 20+ (both expose WebCrypto as globalThis.crypto).
//
// Model: each MSP has one vault. Techs unlock it with a vault passphrase.
// The server only ever stores { ct, iv } per credential, plus the vault's salt.

const subtle = globalThis.crypto.subtle;
const enc = new TextEncoder();
const dec = new TextDecoder();

// PBKDF2-SHA256. OWASP (2023) floor is 600k; this is ~600x the old 1000 and makes
// offline guessing far more expensive. NOTE: this does NOT save a weak passphrase
// (see zk exploit 2 / ZK-NOTES) — a passphrase policy or a memory-hard KDF
// (Argon2id/scrypt) is the real fix for guessability.
export const KDF_ITERATIONS = 600000;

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
// extractable:false — the raw key bytes can never leave WebCrypto, so an XSS
// payload cannot export and exfiltrate the key (fixes exploit 4).
export async function deriveVaultKey(passphrase, saltB64) {
  const material = await subtle.importKey("raw", enc.encode(passphrase), "PBKDF2", false, ["deriveKey"]);
  return subtle.deriveKey(
    { name: "PBKDF2", hash: "SHA-256", salt: unb64(saltB64), iterations: KDF_ITERATIONS },
    material,
    { name: "AES-GCM", length: 256 },
    false,                 // non-extractable
    ["encrypt", "decrypt"]
  );
}

// Bind a blob to the exact record it belongs to. AES-GCM authenticates this as
// associated data, so a ciphertext copied onto another record fails to decrypt
// (fixes exploit 3).
function aadFor(context) {
  return enc.encode(`msp:${context.accountId}:${context.companyId}:${context.recordId}`);
}

// Encrypt a credential secret. Returns what gets POSTed to the server.
// context = { accountId, companyId, recordId }
export async function encryptSecret(key, plaintext, context) {
  // Fresh random 96-bit IV per encryption. Never derive the IV from the record,
  // or two encryptions of one record share a keystream (fixes exploit 1).
  const iv = globalThis.crypto.getRandomValues(new Uint8Array(12));
  const ct = await subtle.encrypt(
    { name: "AES-GCM", iv, additionalData: aadFor(context) },
    key,
    enc.encode(plaintext)
  );
  return { ct: b64(new Uint8Array(ct)), iv: b64(iv) };
}

// Decrypt a credential the server sent back. The context must match what it was
// encrypted with, or the GCM tag check fails.
export async function decryptSecret(key, blob, context) {
  const pt = await subtle.decrypt(
    { name: "AES-GCM", iv: unb64(blob.iv), additionalData: aadFor(context) },
    key,
    unb64(blob.ct)
  );
  return dec.decode(pt);
}

// Remember the unlocked vault so the tech doesn't retype the passphrase on every
// page. The key is stored as a NON-EXTRACTABLE CryptoKey object in IndexedDB, not
// as raw bytes in localStorage. A later XSS can call encrypt/decrypt only while the
// tab is open; it can never read out the key to use offline from another machine.
const KEY_DB = "mspvault";
const KEY_STORE = "keys";
const KEY_ID = "vaultKey";
const memoryKeyStore = new Map(); // fallback where IndexedDB is absent (e.g. Node)

function hasIndexedDB() {
  return typeof globalThis.indexedDB !== "undefined";
}

function idbOpen() {
  return new Promise((resolve, reject) => {
    const req = globalThis.indexedDB.open(KEY_DB, 1);
    req.onupgradeneeded = () => req.result.createObjectStore(KEY_STORE);
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

function idbPut(value) {
  return idbOpen().then((db) => new Promise((resolve, reject) => {
    const tx = db.transaction(KEY_STORE, "readwrite");
    tx.objectStore(KEY_STORE).put(value, KEY_ID);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  }));
}

function idbGet() {
  return idbOpen().then((db) => new Promise((resolve, reject) => {
    const tx = db.transaction(KEY_STORE, "readonly");
    const req = tx.objectStore(KEY_STORE).get(KEY_ID);
    req.onsuccess = () => resolve(req.result || null);
    req.onerror = () => reject(req.error);
  }));
}

export async function rememberVaultKey(storage, key) {
  if (hasIndexedDB()) {
    await idbPut(key);               // structured-clone of a non-extractable CryptoKey
  } else {
    memoryKeyStore.set(KEY_ID, key); // tab-lifetime fallback; still never raw bytes
  }
  // Only a non-secret marker goes in localStorage.
  storage?.setItem?.("mspvault.hasVaultKey", "1");
}

export async function restoreVaultKey(storage) {
  if (storage?.getItem && !storage.getItem("mspvault.hasVaultKey")) {
    // fall through: a marker is optional, still try the key stores
  }
  if (hasIndexedDB()) return (await idbGet()) || null;
  return memoryKeyStore.get(KEY_ID) || null;
}

# PT-2026-021: encryption at rest + zero-knowledge crypto

| | |
|---|---|
| **Finding** | PT-2026-021 (High): credential secrets and API tokens stored in plaintext at rest |
| **Issue / PR** | #22 / `fix/pt-2026-021` |
| **Owner** | Josiah McCarthy (Product Security) |
| **Scope** | Server-side encryption at rest (Rails), then the client-side zero-knowledge module (`zk/`) |

## 1. What I fixed (at rest)

- **`Credential#secret`** — Rails Active Record Encryption (`encrypts :secret`), non-deterministic. The column now holds ciphertext; keys come from environment variables (`AR_ENCRYPTION_*`), never the repo. The `secret` column was widened to `text` for the ciphertext payload.
- **`ApiToken`** — the raw token is no longer stored. The server keeps only a SHA-256 **digest** (`token_digest`) and authenticates by comparing digests (`ApiToken.authenticate`). The raw token is shown once at creation and is unrecoverable. The plaintext `token` column is dropped.
- **Proof** — `psql`: `SELECT secret FROM credentials;` shows ciphertext; `SELECT * FROM api_tokens;` has no `token` column, only `token_digest`. Specs in `spec/models/encryption_at_rest_spec.rb` assert the app still reads secrets, the DB holds no plaintext, and the plaintext token column is gone.

## 2. What server-side encryption does and doesn't protect

**Protects against (the key is not in these places):**
- A leaked database backup or dump.
- A read replica or analytics copy.
- SQL injection that can only read table data.
- Physical disk / storage-layer theft.

**Does NOT protect against (the app server holds the key):**
- A compromised app server or a malicious/compromised dependency — it decrypts on demand.
- Anyone with Rails console or production shell access.
- An attacker who also reads the environment / key store (the key and ciphertext are both reachable from the app host).
- A malicious insider with app-level access.
- Anything downstream that legitimately decrypts: logs, exports, API responses.

**The gap:** the server can always read plaintext, because it holds the key. Closing that means the server must *never* hold the key — zero-knowledge, where encryption happens in the browser.

## 3. Zero-knowledge module: four bugs fixed (`zk/vault-crypto.mjs`)

Each has a `node --test` regression test in `zk/test/security.test.mjs` that fails on the old module and passes on the fix. Exploit before/after output is in `zk/evidence/`.

| # | Bug | Exploit (before) | Fix | After |
|---|---|---|---|---|
| 1 | **IV reuse** — IV derived from the record ID, so a rotated password reused the keystream | Recovered the new password from two ciphertexts + the old password | Fresh random 96-bit IV per encryption | XOR attack returns garbage |
| 2 | **Weak KDF** — PBKDF2 at 1000 iterations | Cracked `Riverside2026!` in 0.08s (1248 guesses/sec) | PBKDF2 raised to 600,000 (~390x slower: 31s, 3/sec) | Still cracks the weak passphrase — see below |
| 3 | **Ciphertext swap** — no binding between a blob and its record | A Riverside-only tech saw Harbor's domain admin after a DB swap | AES-GCM `additionalData` binds each blob to `accountId:companyId:recordId` | Decryption refused (GCM tag fails) |
| 4 | **Key in localStorage** — raw, exportable key written to localStorage | One XSS exfiltrated the key and decrypted the whole vault offline | Non-extractable key, stored as a `CryptoKey` in IndexedDB; only a non-secret marker in localStorage | No raw key in storage |

### The KDF caveat (bug 2)
Raising iterations makes guessing ~390x more expensive, but a **guessable passphrase still falls** — `Riverside2026!` (client name + year + symbol) is in any MSP wordlist. KDF hardening buys time; it is not the fix for weak secrets. Hudu would also need:
- A **passphrase policy** (length/entropy minimum, block client-name+year patterns, check against breach lists).
- A **memory-hard KDF** (Argon2id, or scrypt) to blunt GPU/ASIC cracking, not just CPU.

## 4. What zero-knowledge breaks (open problems for Hudu)

If the server can't read secrets, several features that rely on server-side plaintext stop working:
- **Search** over secret values, server-side **CSV export**, the **REST API** returning secrets, the **autofill extension** endpoint, and the **MCP server** — all of these read plaintext today. They would have to move to client-side decryption or be redesigned.
- **Sharing with a second tech / across a team** — the vault key must reach each authorized tech without the server learning it (e.g. per-user keypairs, wrap the vault key to each member's public key).
- **Offboarding & re-keying** — when a tech leaves, the vault key they hold must be rotated and every secret re-encrypted; this needs a defined re-key flow.
- **Recovery** — if the server can't help, a forgotten passphrase means lost data unless there's a recovery mechanism (escrow / recovery key / admin-held wrapping key), which itself must not reintroduce a server-readable path.
- **Integrations** (PSA/RMM/MCP) that need a secret must be granted it explicitly, client-side or via a scoped, audited decryption path.

**Recommendation:** server-side encryption at rest ships now (closes the backup/replica/SQLi exposure in PT-2026-021). Zero-knowledge is a larger project: fix the crypto primitives first (done here), then design sharing, re-keying, recovery, and the integration story before moving secrets behind it.

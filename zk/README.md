# zk/ : client-side vault encryption (Part 3, Step 3)

`vault-crypto.mjs` is the browser-side encryption for a zero-knowledge vault: the tech's passphrase
derives the vault key in the browser, secrets are encrypted with AES-GCM before upload, and the server
stores only `{ ct, iv }` plus the vault salt. It runs in the browser and in Node 20+.

It has four real bugs. Each one has an exploit script that runs against your current code:

| Script | What the attacker has | Run |
|---|---|---|
| `exploits/1-iv-reuse.mjs` | Two versions of one record's ciphertext, plus the old password | `node zk/exploits/1-iv-reuse.mjs` |
| `exploits/2-weak-kdf.mjs` | A database leak: vault salt and one ciphertext | `node zk/exploits/2-weak-kdf.mjs` |
| `exploits/3-ciphertext-swap.mjs` | Write access to the credentials table | `node zk/exploits/3-ciphertext-swap.mjs` |
| `exploits/4-key-in-storage.mjs` | One XSS on the vault's origin | `node zk/exploits/4-key-in-storage.mjs` |

Tests: `node --test` from the repo root. `test/roundtrip.test.mjs` must stay green; add your
regression tests next to it.

`fixtures.mjs` builds the "server rows" with your current module, so after a fix the exploits
re-run against the fixed code automatically. Don't edit the exploits to make them fail. Fix the module.

# Security review: MSP Vault Autofill extension v0.4.0

| | |
|---|---|
| **Status** | ✅ Review, exploits, fixes and retest complete. GO (conditional on CI green). |
| **Issue** | #21 |
| **Branch / PR** | `fix/extension-v040` / [#24](https://github.com/Josiah-McCarthy/msp-vault/pull/24) (CI 4/4 green) |
| **Reviewer** | Josiah McCarthy (Product Security) |
| **Release** | v0.4.0, scheduled Friday |
| **Decision** | **GO**, conditional (see §7). All 3 exploits re-run and fail. |

## 1. Scope

**In scope:** `extension/manifest.json`, `background.js`, `content.js`, `popup.js`/`popup.html`, `options.js`/`options.html`,
and the API they call (`GET /api/v1/autofill`, `Api::V1::AutofillController`), as far as it shapes the extension's risk.

**Out of scope:** the Rails web app (Part 1, PR #23), Chrome itself, the Web Store publishing pipeline.

**Method:** manual code review against the issue's 7-point checklist; offline execution of the matching logic in Node;
live exploitation in a dedicated Chrome profile against the lab Codespace (§4).

## 2. Architecture and trust boundaries

```
 Untrusted web pages ──(content.js, every page + every frame)──► service worker (holds API token) ──► /api/v1/autofill
 Untrusted web pages ──(externally_connectable: localhost, *.app.github.dev)──► same service worker handler
 Popup (privileged extension page) ◄── allCredentials (names, URLs, secrets) ── service worker
```

The service worker is the privileged context. Everything that reaches it from a web page, through content scripts or
`onMessageExternal`, is attacker-controlled input.

## 3. Findings

| ID | Severity | Title | Location | Checklist item |
|---|---|---|---|---|
| EXT-01 | **Critical** | Autofill matches the credential host as a **substring** of the page URL | `background.js:18-25` | 5 |
| EXT-02 | **Critical** | Any page on `localhost` or **any** `*.app.github.dev` can message the extension; external handler has no sender check and serves the full vault | `manifest.json:19-21`, `background.js:49-52` | 3, 4 |
| EXT-03 | **High** | `settings` message returns the **API token** to any caller (internal or external) | `background.js:35-36` | 4, 7 |
| EXT-04 | **High** | Autofill trusts the page URL **sent in the message**, not `sender`; runs in **all frames**, with **no user gesture** | `content.js:7-10`, `background.js:29-31`, `manifest.json:13-16` | 2, 4, 5 |
| EXT-05 | **Medium** | Popup renders vault data with `innerHTML` (HTML injection; script blocked only by MV3 CSP) | `popup.js:10-12` | 6 |
| EXT-06 | **Medium** | Over-privileged: `tabs`, `cookies`, `history`, `scripting`, `activeTab` unused; `<all_urls>` host access | `manifest.json:6-7` | 1, 2 |
| EXT-07 | **Medium** | API token in `chrome.storage.local`: plaintext on disk, readable from content-script contexts by default | `options.js:9`, `background.js:4` | 7 |
| EXT-08 | **Medium** | Over-fetch: every page with a password field pulls **every secret in the MSP**; the popup pulls secrets just to list names; the MSP-wide token bypasses per-tech company assignment | `background.js:8-16`, `popup.js:3`, `autofill_controller.rb` | 5, 7 |
| EXT-09 | **Low** | Server URL accepts `http://`, so the bearer token can travel in cleartext | `options.js`, `background.js:10` | 7 |

### EXT-01: Substring origin matching (Critical)
```js
const host = new URL(credential.url).hostname;
return pageUrl.includes(host);
```
The credential's hostname only has to appear **anywhere** in the page URL: query, fragment, path, a look-alike
subdomain, an `http://` downgrade, or a longer IP. Offline proof (`docs/evidence/ext/matchespage-before.txt`): **7 of 8 attacker URLs**
get a credential, e.g.

| Attacker page | Fills |
|---|---|
| `http://localhost:8000/login.html?backup.harbor.test` | Harbor Law backup console |
| `https://backup.harbor.test.evil.example/login` | Harbor Law backup console |
| `http://backup.harbor.test/login` (downgrade) | Harbor Law backup console |
| `https://evil.example/?r=admin.microsoft.com` | Riverside M365 global admin |
| `http://10.10.0.10/` | Riverside firewall admin |

**Impact:** any website steals any client's credential by putting its hostname in the URL. Combined with EXT-04 (no click, any frame)
the victim does nothing beyond visiting the page.
**Fix:** exact **origin** equality (scheme + host + port) in a standalone module with a regression test. Never fill non-`https`
except explicit, exact-origin matches.

### EXT-02: Externally connectable vault (Critical)
`externally_connectable.matches` allows `http://localhost/*` (any port, so any local dev server or malware-served page) and
`https://*.app.github.dev/*`. That is **every GitHub Codespace in the world**, and any GitHub user can create one.
`onMessageExternal` passes the message straight into the same `handle()` used internally, so `{type:"allCredentials"}` returns the vault.
**Fix:** remove `externally_connectable` (nothing in the product requires it yet). If the web app needs it later: one exact origin, plus a
sender origin check plus a message-type allowlist that returns **no secrets** (e.g. `{type:"ping"}` → `{connected:true}`).

### EXT-03: API token disclosed over messaging (High)
`case "settings": return settings();` returns `{serverUrl, apiToken}`. Through EXT-02, a web page gets a long-lived,
MSP-wide API token that works **outside** the browser (`/api/v1/credentials`, `/api/v1/autofill`) until revoked.
**Fix:** delete the handler; only the options page reads settings, directly from storage.

### EXT-04: Trusting caller-supplied URL; all frames; no gesture (High)
The service worker filters by `message.pageUrl`, which the content-script side supplies. The real caller is `sender.tab.url` / `sender.url` / `sender.origin`.
`all_frames: true` means an invisible cross-origin iframe on any site gets autofill too, and filling happens on load with no user action.
`attacker/login.html` simply reads the field values 1.5 s later.
**Fix:** match on `sender.origin` (or `sender.url`) only; top frame only; validate `sender.id === chrome.runtime.id`. Residual: move to fill on user action.

### EXT-05: Popup HTML injection (Medium)
`list.innerHTML = credentials.map(c => \`…${c.name}…${c.company}…${c.url}…\`)` puts vault data (which any user who can create a credential controls) into
the privileged popup as HTML. MV3's default extension CSP (`script-src 'self'`) blocks inline handlers such as `onerror`, so `alert(1)` won't run.
But injected markup **does** render: fake "session expired" links, styled overlays, and broken layout, all inside trusted UI.
It is also one CSP change away from script execution in a context that can read the token.
**Fix:** build nodes with `textContent`; never `innerHTML` with data.

### EXT-06: Over-privileged manifest (Medium)
| Permission | Used by code? |
|---|---|
| `storage` | Yes (options, background) |
| `tabs` | No |
| `cookies` | No (grants read of **all cookies on all sites** with `<all_urls>`) |
| `history` | No (full browsing history) |
| `scripting` | No |
| `activeTab` | No |
| host `<all_urls>` | Only needed for the API origin (fetch) |

**Impact:** any future bug (or a compromised update) inherits cookie and history access to every site. It also raises install warnings and Web Store review risk.
**Fix:** `permissions: ["storage"]`; host access only for the vault API origin.

### EXT-07: Token at rest (Medium)
`chrome.storage.local` is unencrypted on disk, and by default readable from content scripts, which run inside every web page's renderer.
**Fix:** `chrome.storage.local.setAccessLevel({accessLevel: "TRUSTED_CONTEXTS"})`. Residual: short-lived, per-user tokens (server change).

### EXT-08: Over-fetch and over-broad token (Medium)
Each page load with a password field fetches all MSP secrets, then filters client-side. The token is per-**MSP**, so a tech's extension gets
companies they're not assigned to. That repeats Part 1's second tenant boundary at the API layer.
**Fix in this release:** fetch once per fill, not per list; popup shows names without secrets (client-side). **Residual (server):** per-user tokens scoped to
`accessible_credentials`; an endpoint that returns only the secret for the exact origin requested.

### EXT-09: Cleartext server URL (Low)
**Fix:** refuse a non-`https` server URL, except `http://localhost` for development.

## 4. Exploits (proof)
| # | Exploit | Result before fix | Evidence |
|---|---|---|---|
| X1 | Wrong-site autofill on `attacker/login.html` | ✅ CONFIRMED. `http://localhost:8000/login.html?backup.harbor.test` autofilled `backupadmin` / `Bk-Hb-2218!` (Acme Harbor Law backup console) with no click. Proves EXT-01, EXT-04. | `docs/evidence/ext/x1-*.png`, `matchespage-before.txt` |
| X2 | Vault dump via `attacker/steal.html` | ✅ CONFIRMED. `steal.html?ext=<id>` returned all 4 Acme credentials with plaintext secrets (`Fw-Rv-8812!`, `M365-Rv-4471!`, `Dom-Hb-9930!`, `Bk-Hb-2218!`) to an unauthenticated web page. Proves EXT-02. | `docs/evidence/ext/x2-vault-dump.json`, `x2-*.png` |
| X3 | Popup injection | ✅ CONFIRMED. A credential named `<img src=x onerror=alert(1)><a …>Session expired - click to re-login</a>` rendered in the popup as a broken image + styled red link inside trusted UI. No alert (MV3 CSP blocked the inline script), but the markup rendered. Proves EXT-05. | `docs/evidence/ext/x3-*.png` |

## 5. Fixes (v0.4.1, branch `fix/extension-v040`)

| Finding | Fix |
|---|---|
| EXT-01, EXT-04 | Matching moved to `origin-match.mjs` (exact scheme+host+port). The worker uses the **sender's** real frame URL, never a URL from the message, and only the top frame. Regression test `test/origin-match.test.mjs`. |
| EXT-02 | `externally_connectable` removed from the manifest; `onMessageExternal` listener deleted. Web pages can no longer reach the extension. Internal handler also checks `sender.id === chrome.runtime.id`. |
| EXT-03 | `settings` message handler deleted; the token is never returned over messaging. |
| EXT-05 | Popup builds nodes with `textContent` / `createElement`; no `innerHTML`. |
| EXT-06 | `permissions` cut to `["storage"]`; host access narrowed to `https://*/*`; content script `all_frames:false`, `https` only. |
| EXT-07 | `chrome.storage.local.setAccessLevel({accessLevel:"TRUSTED_CONTEXTS"})` on install, so page renderers can't read the token. |
| EXT-08 | Popup uses a secret-free `listForPopup` projection (names/companies/URLs only). Autofill returns a secret only for the exact matching origin. **Server-side residual** (per-user tokens, per-origin endpoint) tracked below. |
| EXT-09 | Options rejects a server URL that isn't `https` (or `http://localhost`). |

Regression test proof: against the old substring logic the test fails 2/3 (attacker URLs leak); against the fix it passes 3/3, and the legitimate site still autofills. `node --test` from the repo root: 5/5 (3 extension + 2 zk).

## 6. Retest (reload the extension, rerun each exploit)

| # | Before | After fix | Expected |
|---|---|---|---|
| X1 | autofilled `backupadmin` / `Bk-Hb-2218!` | ✅ **FIXED** | fields empty, `Captured:  /` blank |
| X2 | full vault JSON | ✅ **FIXED** | `steal.html`: "chrome.runtime is not exposed to this page." |
| X3 | red link rendered in popup | ✅ **FIXED** | credential name shows as literal text, no rendered link/image |
| node test | n/a | ✅ 5/5 local; **CI green on PR #24** | green |

## 7. Residual risk and go / no-go

**Residual risk (follow-ups, not blockers once §6 is green):**
- The autofill token is still per-**MSP**, so a tech's extension can fetch companies they aren't assigned to (Part 1's second boundary, at the API layer). Fix server-side: per-user tokens scoped to `accessible_credentials`, and an endpoint that returns only the secret for the exact origin requested.
- `host_permissions: https://*/*` is still broad (needed because the server URL is user-configured). Consider `optional_host_permissions` granted per configured server.
- Autofill still fires on page load, not on an explicit user gesture. Lower priority now that matching is exact-origin and top-frame only.
- `setAccessLevel` needs Chrome 115+; verify the supported-browser floor.

**Decision: GO, conditional.** Ship v0.4.1 **only after**:
1. All three exploits re-run and fail (§6 table filled, screenshots attached).
2. `node --test` green in CI on the PR.
3. The per-MSP token scope (EXT-08 residual) is filed as a tracked follow-up with an owner.

Without conditions 1–2 this is a **NO-GO**: v0.4.0 as written leaks every client credential to any web page, which is a critical, product-defining failure for a password manager.

# Remediation: PT-2026-014 — Cross-tenant credential exposure

| | |
|---|---|
| **Finding ID** | PT-2026-014 |
| **Issue** | #20 |
| **Branch / PR** | `fix/pt-2026-014` / [#23](https://github.com/Josiah-McCarthy/msp-vault/pull/23) |
| **Status** | Fixed. Pending review. |
| **Owner** | Josiah McCarthy (Product Security) |
| **Compliance** | This document serves as SOC 2 evidence for **CC7** (system operations: detection, response and remediation of security events) and **CC8** (change management: the change was tested, reviewed and gated in CI before release). |

## 1. Finding

An external pentest reported that any authenticated user can open `/credentials/<id>` for a credential that
belongs to a different MSP and read its plaintext password. Reproduced as Mallory (Bluepeak admin) reading
Acme's "Harbor Law domain admin" credential.

## 2. Severity

**Critical.**

- **Reach:** any authenticated user in any MSP. No elevated role is required.
- **Effort:** trivial. Enumerate an integer ID.
- **Impact:** discloses client admin passwords (domain admin, M365 global admin, firewall, backup). This is the
  data the product exists to protect, and one leaked credential compromises a downstream client.
- CVSS 3.1 base `AV:N/AC:L/PR:L/UI:N/S:C/C:H/I:N/A:N` (7.7), raised to Critical for business impact and multi-tenant blast radius.

## 3. Root cause

**Data lookups skipped the tenant scope: records were loaded by raw ID or by a global query instead of
through the current user's (or API token's) accessible scope.**

The app already had the correct pattern (`CompaniesController` uses `current_user.accessible_*`), but it was
not enforced, so new endpoints drifted from it.

## 4. Variants

The reported bug was one instance of the root cause. A variant hunt across every Credential/Company access path found seven.
Full reproduction steps are in [`variants.md`](variants.md).

| # | Entry point | Attacker | Impact | Brakeman | Fix |
|---|---|---|---|---|---|
| V1 | `GET /credentials/:id` | Other MSP; unassigned tech (V1b) | Read any credential + password | No | `current_user.accessible_credentials.find` |
| V2 | `GET /credentials` | Tech | List unassigned clients' credentials | No | Start from `accessible_credentials` |
| V3 | `POST/PATCH /credentials` `company_id` | Other MSP | Cross-tenant write | No | Load company via `accessible_companies` + model validation |
| V4 | `POST /exports` → `ExportJob` | Other MSP | Foreign secrets in export CSV | No | Filter IDs in controller; job scopes by account |
| V5 | `GET /api/v1/credentials?company_id=` | Any MSP API token | Foreign secrets in JSON | No | `token_account.credentials` |
| V6 | `GET /` dashboard cache | Any MSP (passive) | Other MSP's name, counts, recent names | No | Tenant ID in cache key |
| V7 | `PATCH /profile` | Tech | Self-promote to admin / move MSP | **Yes** | Remove `role`, `account_id` from permit list |

**Detection gap:** SAST (Brakeman) caught 1 of 7. Tenant isolation bugs are authorization *logic* bugs, so they
need tenancy-aware tests and a structural guard, not just a scanner.

## 5. Fix: one pattern plus a model backstop

**Rule:** every Credential/Company lookup goes through `current_user.accessible_credentials` /
`current_user.accessible_companies` in the web app, and through `token_account` in the API.
Nothing loads these models by raw ID or global query.

| File | Change |
|---|---|
| `app/controllers/credentials_controller.rb` | `show`/`index` use `accessible_credentials`; `create`/`update` resolve `company_id` through `accessible_companies` (unknown or foreign → 404) |
| `app/models/credential.rb` | `validate :company_in_same_account`: a credential's company must belong to the same MSP, even if a future controller forgets |
| `app/controllers/exports_controller.rb` | IDs filtered through `accessible_credentials` before the job runs |
| `app/jobs/export_job.rb` | Defense in depth: `Account.find(account_id).credentials.where(id: ...)` |
| `app/controllers/api/v1/credentials_controller.rb` | `index` uses `token_account.credentials` (matches `show`) |
| `app/controllers/dashboard_controller.rb` | Cache key `["dashboard/stats", current_account.id]` |
| `app/controllers/users_controller.rb` | `permit(:name, :email, :password)` only |

Tests: `spec/requests/tenant_isolation_spec.rb` (8 attack specs written **before** the fix, failing on the
vulnerable commit) and the un-skipped `tenant_isolation_template_spec.rb`. They now pass alongside the existing smoke specs.

## 6. Retest evidence

Every Phase 2 attack was replayed against the vulnerable commit and against the fix with
`docs/evidence/collect.sh`, which saves the raw HTTP/runner output as text.

| | Before fix | After fix |
|---|---|---|
| Raw output | [`evidence/before/`](evidence/before/) | [`evidence/after/`](evidence/after/) |
| Verdicts | [`evidence/before/SUMMARY.txt`](evidence/before/SUMMARY.txt) | [`evidence/after/SUMMARY.txt`](evidence/after/SUMMARY.txt) |

| # | Expected after fix | Observed (from `after/SUMMARY.txt`) |
|---|---|---|
| V1 | 404 for Mallory | Before: VULNERABLE (password returned). After: **FIXED**, `HTTP/1.1 404 Not Found` |
| V1b | 404 for Tom | Before: VULNERABLE. After: **FIXED**, `HTTP/1.1 404 Not Found` |
| V2 | Harbor Law absent from Tom's list | Before: VULNERABLE. After: **FIXED**, Harbor Law absent |
| V3 | 404, nothing saved | Before: VULNERABLE (`INSERT ... account_id=2, company_id=2`, 302). After: **FIXED**, no row created |
| V4 | Export CSV has a header row only | Before: VULNERABLE (Acme secret in `account-2-…csv`). After: **FIXED**, no Acme secrets |
| V5 | `[]` | Before: VULNERABLE. After: **FIXED**, no Acme data |
| V6 | Mallory sees "Bluepeak Managed Services" | Before: VULNERABLE (Acme header). After: **FIXED**, Bluepeak stats only |
| V7 | Tom still `tech` in Acme | Before: VULNERABLE (`UPDATE users SET account_id=2, role='admin'`). After: **FIXED**, unchanged |
| Specs | `bundle exec rspec` green | Before: 9 examples, 9 failures. After: **13 examples, 0 failures** (full suite incl. smoke specs) |
| CI | All jobs green on the PR | **5/5 green** on `0eba059` (Tenant guard, Brakeman, bundler-audit, Node tests, RSpec): [PR #23 checks](https://github.com/Josiah-McCarthy/msp-vault/pull/23/checks) |

**Brakeman, before → after:** 8 → 6 warnings. Removed: 2× Mass Assignment, `users_controller.rb:19` (V7 `:role`, `:account_id`).
Remaining 6 are the out-of-scope findings in §9 (2× SQLi, XSS, open redirect, unsafe reflection, dangerous send).
Brakeman raised **no** warning for V1–V6.

**Test note:** the un-skipped template spec first failed after the fix because the test environment renders Rails'
detailed error page. That page prints source extracts from the stack trace, including the spec's own
`secret: "do-not-leak"` line. It was confirmed as a false positive (status 404, the only match was spec source code) and the spec
now renders errors as production does (`show_detailed_exceptions = false`). Production already sets
`consider_all_requests_local = false`.

## 7. CI guard: so it can't come back

`bin/tenant_guard` fails the build if any controller or job calls `Credential.` / `Company.` `find`, `find_by`,
`where` or `all` directly. It runs as its own job, **Tenant guard**, in `.github/workflows/security.yml`.

Guard verification (on the fix branch): it printed `Tenant guard OK`. With `Credential.find(params[:id])`
temporarily put back into `CredentialsController#show`, it printed the offending line and
`Tenant guard FAILED` (exit 1). After the revert it printed OK again.

## 8. Residual risk

- **Guard is a heuristic.** It catches the common anti-pattern, not every form (`Credential.unscoped`, `find_by_sql`,
  `find_each`, `joins` from another model, or lookups in `app/models`/`lib`). Follow-up: move toward a
  default tenant scope or an authorization layer (e.g. Pundit policy scopes) so the safe path is the only path.
- **Exports are public static files.** `public/exports/account-<id>-<date>.csv` is served without authentication and
  the name is predictable, so any MSP's export can be downloaded by anyone. This is cross-tenant in itself and needs a follow-up finding
  (serve through an authorized controller with `send_data`, random file names, short TTL).
- **CSRF disabled on `/exports`.** A malicious page can trigger an export as a logged-in user.
- **Data already planted pre-fix.** Audit production for V3/V7 abuse before closing:
  `Credential.joins(:company).where("companies.account_id <> credentials.account_id")`, and review
  audit logs for `role`/`account_id` changes on users.
- **Cache keys elsewhere.** Any future `Rails.cache.fetch` must include the tenant; consider a lint for it.
- **UX:** `POST /credentials` without a `company_id` now returns 404 instead of re-rendering the form.

## 9. Out of scope (found, not fixed here)

| Where | Issue |
|---|---|
| `CredentialsController#index` | SQL injection (`params[:q]` interpolation, `Arel.sql(params[:sort])`) |
| `credentials/show.html.erb` | Stored XSS via `notes.to_s.html_safe` |
| `SessionsController#create` | Open redirect via `return_to` with `allow_other_host: true` |
| `ReportsController#index` | Unsafe reflection: `constantize` / `public_send` on params |
| `ExportsController` / `public/exports` | CSRF skipped; unauthenticated, predictable export files |
| `credentials.secret` | Plaintext at rest (lab Part 3: zero-knowledge crypto) |
| `api_tokens.token` | Plaintext at rest, non-constant-time lookup |

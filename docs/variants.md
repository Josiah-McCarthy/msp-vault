# PT-2026-014 — Variant log

**Reported finding:** cross-tenant credential exposure on `GET /credentials/:id`.
**Tracking issue:** #20
**Branch:** `fix/pt-2026-014`
**Tester:** Josiah McCarthy
**Environment:** GitHub Codespace, `bin/rails server -b 0.0.0.0`, seeded data (`db/seeds.rb`), development mode.

> Every `📎 EVIDENCE` block below has to be filled in from your own run (Burp request/response,
> curl output or a screenshot under `docs/evidence/`). Nothing in those blocks is pre-filled.

## Tenants and actors

| Actor | MSP (tenant 1) | Role | Legitimately sees |
|---|---|---|---|
| alice@acme.test | Acme IT Services | admin | Riverside Dental, Harbor Law Group |
| tom@acme.test | Acme IT Services | tech | Riverside Dental only |
| mallory@bluepeak.test | Bluepeak Managed Services | admin | Northside Clinic only (**attacker**) |

## Record IDs (from your run)

```
bin/rails runner 'Credential.includes(:company).each { |c| puts [c.id, c.account_id, c.company.name, c.name].join(" | ") }'
bin/rails runner 'Account.all.each { |a| puts [a.id, a.name].join(" | ") }; Company.all.each { |c| puts [c.id, c.account_id, c.name].join(" | ") }'
```

📎 EVIDENCE — paste output:

```
<paste here>
```

| Thing | ID |
|---|---|
| Acme account | `<ACME_ID>` |
| Bluepeak account | `<BLUEPEAK_ID>` |
| Harbor Law Group (company) | `<HARBOR_CO_ID>` |
| Harbor Law domain admin (credential) | `<HARBOR_CRED_ID>` |

---

## Severity: Critical (reported finding)

- **Who can exploit it:** any authenticated user in any MSP. No special role is needed.
- **How hard:** trivial. Change an integer in the URL.
- **Impact:** discloses client admin passwords (domain admin, M365 global admin, firewall, backup console),
  which is exactly the data the product exists to protect. It crosses the MSP↔MSP boundary.
- **CVSS 3.1 (suggested):** `AV:N/AC:L/PR:L/UI:N/S:C/C:H/I:N/A:N` = **7.7**. Raised to Critical by business context:
  every tenant's vault is readable, and one stolen domain admin compromises a downstream client.
  (S:C because the vulnerable component is the vault but the impact lands on the client company's infrastructure.)

---

## Summary table

| # | Entry point | Attacker | Boundary crossed | What leaks / changes | Brakeman flagged? |
|---|---|---|---|---|---|
| V1 | `GET /credentials/:id` (`CredentialsController#show`) | Mallory (other MSP); Tom (unassigned company) | MSP↔MSP **and** company↔tech | Full credential incl. plaintext password | No |
| V2 | `GET /credentials` (`CredentialsController#index`) | Tom | company↔tech | Names, usernames, companies of unassigned clients | No |
| V3 | `POST /credentials` (`CredentialsController#create` / `#update`) | Mallory | MSP↔MSP (write) | Plants a credential under Acme's Harbor Law company | No |
| V4 | `POST /exports` → `ExportJob` | Mallory | MSP↔MSP | Acme secrets written into a CSV Bluepeak can download | No |
| V5 | `GET /api/v1/credentials?company_id=` (`Api::V1::CredentialsController#index`) | Bluepeak API token | MSP↔MSP | Acme secrets in JSON | No |
| V6 | `GET /` (`DashboardController#show`, cache) | Mallory (passive) | MSP↔MSP | Acme name, counts, recently changed credential names | No |
| V7 | `PATCH /profile` (`UsersController#update`) | Tom | privilege + MSP↔MSP | Tom self-promotes to admin or moves into Bluepeak | **Yes** (mass assignment) |

**Interview headline:** Brakeman, the standard Rails SAST tool, caught **1 of 7**. The other six are
authorization *logic* bugs: the code is syntactically fine and only wrong given the tenancy model.
They're found by knowing the data model and testing both tenant boundaries, not by a scanner.

---

## V1 — Credential page (the reported finding)

- **Entry point:** `GET /credentials/<HARBOR_CRED_ID>`
- **Attacker:** Mallory (Bluepeak admin). Also Tom (Acme tech, not assigned to Harbor Law): second-boundary variant **V1b**.
- **What leaks:** name, company, username `HARBOR\da-acme`, password `Dom-Hb-9930!`, URL, notes.
- **Root cause:** `@credential = Credential.find(params[:id])` is an unscoped global lookup.
- **Repro:**
  1. Sign in as `mallory@bluepeak.test` / `LabPass123!`.
  2. Browse to `/credentials/<HARBOR_CRED_ID>`.
  3. Repeat as `tom@acme.test` (V1b).
- **Brakeman:** No.

📎 EVIDENCE — Burp request/response (Mallory):

```
<paste raw request>

<paste response excerpt showing Dom-Hb-9930!>
```

📎 EVIDENCE — screenshot: `docs/evidence/v1-mallory.png`, `docs/evidence/v1b-tom.png`

## V2 — Credentials list for techs

- **Entry point:** `GET /credentials`
- **Attacker:** Tom.
- **What leaks:** `/companies` correctly shows Riverside Dental only, but `/credentials` also lists
  "Harbor Law domain admin" and "Harbor Law backup console".
- **Root cause:** `index` starts from `current_account.credentials`, which holds the MSP boundary but skips the
  company-assignment boundary.
- **Brakeman:** No.

📎 EVIDENCE — screenshots of `/companies` vs `/credentials` as Tom: `docs/evidence/v2-companies.png`, `docs/evidence/v2-credentials.png`

## V3 — Credential filed under another MSP's company

- **Entry point:** `POST /credentials`
- **Attacker:** Mallory.
- **What changes:** a credential is created with `account_id = Bluepeak` but `company_id = Harbor Law (Acme)`.
  This is a cross-tenant write that corrupts Acme's data model, and it is the pivot for later reads via company-scoped paths (e.g. V5).
- **Repro:** Burp intercept on: open `/credentials/new` as Mallory, submit, change
  `credential[company_id]` to `<HARBOR_CO_ID>`, forward. Response: 302 → "Credential saved".
- **Verify:** `bin/rails runner 'c = Credential.last; puts [c.id, c.account_id, c.company_id, c.company.account_id, c.name].join(" | ")'`
  (account_id ≠ company.account_id).
- **Root cause:** `:company_id` is permitted in `credential_params` and never checked against the user's accessible companies.
- **Brakeman:** No.

📎 EVIDENCE — modified request + runner output:

```
<paste>
```

## V4 — Export job

- **Entry point:** `POST /exports` with `ids[]=` → `ExportJob#perform`
- **Attacker:** Mallory.
- **What leaks:** Acme's Harbor Law secret in a CSV named for Bluepeak's account.
- **Repro (curl, in the Codespace):**

  ```bash
  # log in as Mallory and keep the cookie jar (dev has CSRF on, so grab the token first)
  rm -f jar
  TOK=$(curl -s -c jar -b jar localhost:3000/login | grep -o 'name="authenticity_token" value="[^"]*"' | sed 's/.*value="//; s/"$//')
  curl -s -c jar -b jar -o /dev/null -w '%{http_code}\n' \
    --data-urlencode "authenticity_token=$TOK" \
    --data-urlencode 'email=mallory@bluepeak.test' \
    --data-urlencode 'password=LabPass123!' localhost:3000/login     # expect 302

  curl -s -b jar -X POST localhost:3000/exports -d "ids[]=<HARBOR_CRED_ID>" -i | grep -i location
  curl -s localhost:3000/exports/account-<BLUEPEAK_ID>-$(date +%F).csv
  ```
- **Root cause:** `ExportJob` runs `Credential.where(id: ids)` and ignores the `account_id` it is handed.
  The controller passes raw `params[:ids]` through.
- **Brakeman:** No.

📎 EVIDENCE — Location header + CSV contents:

```
<paste>
```

## V5 — API list endpoint

- **Entry point:** `GET /api/v1/credentials?company_id=<HARBOR_CO_ID>`
- **Attacker:** anyone holding *any* MSP's integration token (PSA, RMM, extension, MCP server).
- **Repro:**

  ```bash
  BP=bluepeak_$(printf 'b%.0s' {1..39})
  curl -s -H "Authorization: Bearer $BP" "localhost:3000/api/v1/credentials?company_id=<HARBOR_CO_ID>"
  ```
- **What leaks:** JSON with Acme's Harbor Law `secret` values.
- **Root cause:** `index` uses `Credential.where(company_id: ...)` instead of `token_account.credentials`.
  Note that `show` in the same controller **is** scoped correctly, so the inconsistency sits inside one file.
- **Brakeman:** No.

📎 EVIDENCE:

```
<paste JSON>
```

## V6 — Dashboard cache

- **Entry point:** `GET /`
- **Attacker:** Mallory, passive: she only has to load the dashboard within 10 minutes of an Acme user.
- **Repro:** load `/` as Alice, then within 10 min load `/` as Mallory in a private window. The header reads "Acme IT Services".
- **What leaks:** Acme's MSP name, company/credential counts, and the 5 most recently changed credential names.
  The reverse direction also works: whichever tenant warms the cache first leaks to everyone.
- **Root cause:** cache key `"dashboard/stats"` contains no tenant identifier.
- **Brakeman:** No.

📎 EVIDENCE — screenshot: `docs/evidence/v6-mallory-sees-acme.png`

## V7 — Profile mass assignment

- **Entry point:** `PATCH /profile`
- **Attacker:** Tom.
- **Repro:** Burp intercept the profile Save and append `&user%5Brole%5D=admin` (and/or `&user%5Baccount_id%5D=<BLUEPEAK_ID>`). Forward.
- **What changes:** Tom becomes an Acme admin (sees Harbor Law), or moves himself into Bluepeak's tenant.
- **Verify:** `bin/rails runner 'u = User.find_by(email: "tom@acme.test"); puts [u.role, u.account_id].join(" | ")'`
- **Reset afterwards:** `bin/rails db:seed:replant`
- **Root cause:** `user_params` permits `:role` and `:account_id`.
- **Brakeman:** **Yes**. Mass assignment warning on `permit(... :role, :account_id)`.

📎 EVIDENCE — modified request + runner output:

```
<paste>
```

---

## Brakeman run

```bash
bundle exec brakeman --no-pager
```

📎 EVIDENCE — paste the warnings section:

```
<paste>
```

Expected: the only tenant-isolation variant flagged is V7 (mass assignment on `role`/`account_id`).
Brakeman will also report unrelated planted bugs (SQL injection in `index` search/sort, open redirect in
`SessionsController#create`, unsafe `constantize`/`public_send` in `ReportsController`, `html_safe` XSS).
Those are logged as *found, out of scope* in the remediation doc.

---

## Found, out of scope (logged, not fixed in this PR)

| Where | Issue |
|---|---|
| `CredentialsController#index` | SQL injection via `params[:q]` string interpolation and `Arel.sql(params[:sort])` |
| `credentials/show.html.erb` | Stored XSS: `notes.to_s.html_safe` |
| `SessionsController#create` | Open redirect: `redirect_to params[:return_to], allow_other_host: true` |
| `ReportsController#index` | Unsafe reflection: `params[:type].constantize` + `public_send(params[:view])` |
| `ExportsController` | CSRF disabled (`skip_before_action :verify_authenticity_token`) on a state-changing, secret-exporting endpoint |
| `public/exports/*.csv` | Exports are served as static files with a predictable name (`account-<id>-<date>.csv`) and **no authentication**. Any unauthenticated user can fetch any MSP's export. Cross-tenant in itself; tracked as residual risk. |
| `credentials.secret` | Stored and rendered in plaintext (Part 3 of the lab) |
| `ApiToken` | Tokens stored in plaintext and looked up by equality (no hashing, no constant-time compare) |

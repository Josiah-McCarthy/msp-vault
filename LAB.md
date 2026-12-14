# MSP Vault: Hudu prep lab

A deliberately vulnerable, Hudu-style IT documentation app, built to practice Rails product security.
Synthetic data only. Never deploy it.

## What the app models

```
MSP (Account)                 <- tenant boundary 1: MSP vs MSP
 ├── Users (admin | tech)
 ├── API tokens (PSA, RMM, extension, MCP)
 └── Client companies          <- tenant boundary 2: techs see only assigned companies
      └── Credentials (name, username, secret, url, notes)
```

`CompaniesController` is the reference pattern: every lookup goes through
`current_user.accessible_companies` / `accessible_credentials`. Most bugs are places that skip it.

## Setup (GitHub Codespaces)

1. On the repo page: **Code > Codespaces > Create codespace on main**.
2. Wait for `bin/setup` to finish (gems, database, seed data). First boot takes a few minutes.
3. Run `bin/rails server -b 0.0.0.0`, then open the forwarded port 3000.
4. Run the specs any time with `bundle exec rspec`, and Brakeman with `bundle exec brakeman`.

## Logins (password for all: `LabPass123!`)

| User | MSP | Role | Can see |
|---|---|---|---|
| alice@acme.test | Acme IT Services | admin | Riverside Dental, Harbor Law Group |
| tom@acme.test | Acme IT Services | tech | Riverside Dental only |
| mallory@bluepeak.test | Bluepeak Managed Services | admin | Northside Clinic only (your attacker) |

API tokens (seeded): Acme `acme_` + 43 `a`, Bluepeak `bluepeak_` + 39 `b`.

## The loop for every bug

1. Open the issue (Lab 01 to Lab 18). Read the hint, not the code first.
2. **Attack it.** Use curl or Burp as the attacker account. Save the request and response in the issue as proof.
3. Branch: `git switch -c fix/lab-01-idor`.
4. **Write the failing spec first** (copy `spec/requests/tenant_isolation_template_spec.rb`). Run it and watch it fail.
5. Fix the code. Run the spec and watch it pass. Run the full suite.
6. Open a PR that says `Fixes #<issue>`, with: root cause, fix, proof (spec), and what Brakeman said before and after.
7. CI green, then merge.

## Bug index

| Lab | Area | Title |
|---|---|---|
| 01 | Authorization | Credential page leaks across MSPs |
| 02 | Authorization | Techs see client companies they are not assigned to |
| 03 | Injection | Credential search |
| 04 | Injection | Credential sort |
| 05 | Mass assignment | Profile update |
| 06 | Mass assignment | Credential company |
| 07 | Reflection | Reports |
| 08 | Redirects | After login |
| 09 | Sessions | Session cookie after logout |
| 10 | CSRF | Export endpoint |
| 11 | XSS | Credential notes |
| 12 | Jobs | Export job tenant context |
| 13 | Files | Export download |
| 14 | API | Credential list endpoint |
| 15 | API | Token storage |
| 16 | Caching | Dashboard |
| 17 | Logging | Request parameter logs |
| 18 | CI | Harden the pipeline |

## Brakeman scoreboard (fill in as you go)

Run `bundle exec brakeman` before you start. For each lab, mark whether Brakeman flagged it.
The point to take into the interview: which classes a scanner finds, and which only a human
with a two-tenant test finds.

| Lab | Brakeman flagged it? | Warning type |
|---|---|---|
| 01 | | |
| ... | | |

# MSP Vault: Hudu prep lab

A deliberately vulnerable, Hudu-style IT documentation app, built to practice the work in the
Product Security Engineer job description. Synthetic data only. Never deploy it.

Three parts, each one scenario from the job, each tracked as one GitHub issue:

| Part | Scenario | JD duties | Time | Fast track |
|---|---|---|---|---|
| 1 | Pentest finding to remediation | Multi-tenant isolation, authz, own pentest findings, ship fixes | ~2.5 h | Steps 1, 2, 4 |
| 2 | Extension security sign-off before a release | Browser extension security, credential handling | ~1.5 h | Review + exploit |
| 3 | Credential storage finding, then fix the zero-knowledge crypto | Credential storage, champion zero-knowledge | ~2 h | Steps 1, 2 |

Other bugs exist in the code (SQLi, XSS, open redirect and more). They are out of scope.
If you notice one, log it as "found, out of scope" in your write-up, the way you would on a real engagement.

## What the app models

```
MSP (Account)                 <- tenant boundary 1: MSP vs MSP
 ├── Users (admin | tech)
 ├── API tokens (PSA, RMM, the browser extension, an MCP server)
 └── Client companies          <- tenant boundary 2: techs see only assigned companies
      └── Credentials (name, username, secret, url, notes)
```

`CompaniesController` is the reference pattern: every lookup goes through
`current_user.accessible_companies` / `accessible_credentials`.

## Setup (GitHub Codespaces)

1. Repo page: **Code > Codespaces > Create codespace on main**. First boot runs `bin/setup` (a few minutes).
2. `bin/rails server -b 0.0.0.0`, then open forwarded port 3000.
3. `bundle exec rspec` for specs, `bundle exec brakeman` for SAST.

## Logins (password for all: `LabPass123!`)

| User | MSP | Role | Can see |
|---|---|---|---|
| alice@acme.test | Acme IT Services | admin | Riverside Dental, Harbor Law Group |
| tom@acme.test | Acme IT Services | tech | Riverside Dental only |
| mallory@bluepeak.test | Bluepeak Managed Services | admin | Northside Clinic only (your attacker) |

Seeded API tokens: Acme is `acme_` followed by 43 `a`; Bluepeak is `bluepeak_` followed by 39 `b`.

## Working rules for every part

- Attack first, save the request and response as proof.
- Failing spec (or failing test) before the fix. Then the fix. Then it passes.
- One PR per part, with `Fixes #<issue>`, root cause, fix, and proof. CI must be green.
- Finish with the write-up the issue asks for. That write-up is your interview story.

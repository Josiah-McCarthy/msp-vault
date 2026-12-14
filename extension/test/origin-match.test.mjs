import { test } from "node:test";
import assert from "node:assert/strict";
import { originMatches, credentialsForPage } from "../origin-match.mjs";

// The four seeded Acme credential URLs (db/seeds.rb).
const CREDS = [
  { name: "Riverside firewall admin",   url: "https://10.10.0.1" },
  { name: "Riverside M365 global admin", url: "https://admin.microsoft.com" },
  { name: "Harbor Law domain admin",     url: "rdp://dc01.harbor.local" },
  { name: "Harbor Law backup console",   url: "https://backup.harbor.test" },
];

// Attacker-controlled pages from the Part 2 exploit (X1). None may autofill.
const ATTACKER_PAGES = [
  "http://localhost:8000/login.html?backup.harbor.test",   // host in query
  "http://localhost:8000/login.html#backup.harbor.test",   // host in fragment
  "http://localhost:8000/backup.harbor.test/login.html",   // host in path
  "https://backup.harbor.test.evil.example/login",         // look-alike subdomain
  "http://backup.harbor.test/login",                       // http downgrade
  "https://evil.example/?r=admin.microsoft.com",           // host in query
  "http://10.10.0.10/",                                    // longer IP contains 10.10.0.1
];

test("attacker pages get no credential (regression for EXT-01)", () => {
  for (const page of ATTACKER_PAGES) {
    assert.deepEqual(
      credentialsForPage(CREDS, page), [],
      `leaked a credential to ${page}`
    );
  }
});

test("the real site still autofills its own credential", () => {
  const hits = credentialsForPage(CREDS, "https://backup.harbor.test/login");
  assert.deepEqual(hits.map((c) => c.name), ["Harbor Law backup console"]);
});

test("exact origin only; unrelated site gets nothing", () => {
  assert.equal(originMatches("https://admin.microsoft.com", "https://admin.microsoft.com/login"), true);
  assert.equal(originMatches("https://admin.microsoft.com", "https://login.microsoftonline.com/"), false);
  assert.equal(originMatches("https://backup.harbor.test", "http://backup.harbor.test/"), false);
  assert.equal(originMatches("rdp://dc01.harbor.local", "https://dc01.harbor.local/"), false);
});

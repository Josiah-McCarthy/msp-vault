#!/usr/bin/env bash
# PT-2026-014 evidence collector.
#
# Replays every variant (V1-V7) against a running dev server and saves the raw
# HTTP / runner / tool output as text, so the evidence is reproducible and diffable.
#
#   Terminal 1:  bin/rails server -b 0.0.0.0
#   Terminal 2:  docs/evidence/collect.sh before   # on the vulnerable code
#                docs/evidence/collect.sh after    # on the fixed code
#
# Output: docs/evidence/<mode>/*.txt and docs/evidence/<mode>/SUMMARY.txt
# It cleans up after itself (deletes the planted V3 credential, resets Tom).
set -uo pipefail
cd "$(dirname "$0")/../.."

MODE="${1:?usage: docs/evidence/collect.sh before|after}"
BASE="${BASE:-http://localhost:3000}"
OUT="docs/evidence/$MODE"
JARS="$(mktemp -d)"
PASS='LabPass123!'
mkdir -p "$OUT"
: > "$OUT/SUMMARY.txt"

stamp() { echo "# $(date -u +%FT%TZ)  commit $(git rev-parse --short HEAD)  mode=$MODE"; }
verdict() { printf '%-4s %-11s %s\n' "$1" "$2" "$3" | tee -a "$OUT/SUMMARY.txt"; }
runner() { bin/rails runner "$1" 2>/dev/null; }
# Use the page-wide <meta name="csrf-token">. The first hidden authenticity_token on a signed-in page
# belongs to the "Log out" button_to form, and with per-form CSRF tokens that token is only valid for
# DELETE /logout. Rails accepts the global meta token for any form.
token_from() { grep -o 'name="csrf-token" content="[^"]*"' | head -1 | sed 's/.*content="//; s/"$//'; }

login() { # login <name> <email>
  local jar="$JARS/$1" tok code
  tok=$(curl -s -c "$jar" -b "$jar" "$BASE/login" | token_from)
  code=$(curl -s -c "$jar" -b "$jar" -o /dev/null -w '%{http_code}' \
    --data-urlencode "authenticity_token=$tok" --data-urlencode "email=$2" \
    --data-urlencode "password=$PASS" "$BASE/login")
  [ "$code" = 302 ] || { echo "Login failed for $2 (HTTP $code). Is the server running on $BASE?"; exit 1; }
}
http() { curl -s -i -b "$JARS/$1" -c "$JARS/$1" "${@:2}"; } # http <user> curl-args...

curl -s -o /dev/null "$BASE/up" || { echo "Server not reachable at $BASE. Start it with: bin/rails server -b 0.0.0.0"; exit 1; }

# ---------- IDs ----------
runner '
  acme = Account.find_by!(name: "Acme IT Services"); bp = Account.find_by!(name: "Bluepeak Managed Services")
  law = Company.find_by!(name: "Harbor Law Group"); cred = Credential.find_by!(name: "Harbor Law domain admin")
  puts "ACME_ID=#{acme.id}"; puts "BP_ID=#{bp.id}"; puts "HARBOR_CO=#{law.id}"; puts "HARBOR_CRED=#{cred.id}"
' > "$JARS/ids"
# shellcheck disable=SC1091
. "$JARS/ids"
{ stamp; cat "$JARS/ids"; echo
  runner 'Credential.includes(:company).order(:id).each { |c| puts [c.id, c.account_id, c.company.name, c.name].join(" | ") }'
} > "$OUT/00-ids.txt"

login mallory mallory@bluepeak.test
login tom tom@acme.test
login alice alice@acme.test
SECRET='Dom-Hb-9930!'

# ---------- V1 / V1b ----------
{ stamp; echo "## Mallory (Bluepeak) GET /credentials/$HARBOR_CRED"; http mallory "$BASE/credentials/$HARBOR_CRED"; } > "$OUT/v1-mallory.txt"
{ stamp; echo "## Tom (Acme tech, not on Harbor Law) GET /credentials/$HARBOR_CRED"; http tom "$BASE/credentials/$HARBOR_CRED"; } > "$OUT/v1b-tom.txt"
grep -q "$SECRET" "$OUT/v1-mallory.txt" && verdict V1 VULNERABLE "Mallory read Harbor Law domain admin password" || verdict V1 FIXED "$(grep -m1 '^HTTP' "$OUT/v1-mallory.txt" | tr -d '\r')"
grep -q "$SECRET" "$OUT/v1b-tom.txt" && verdict V1b VULNERABLE "Tom read unassigned company's password" || verdict V1b FIXED "$(grep -m1 '^HTTP' "$OUT/v1b-tom.txt" | tr -d '\r')"

# ---------- V2 ----------
{ stamp; echo "## Tom GET /companies"; http tom "$BASE/companies"; echo; echo "## Tom GET /credentials"; http tom "$BASE/credentials"; } > "$OUT/v2-tom-lists.txt"
http tom "$BASE/credentials" | grep -q "Harbor Law" && verdict V2 VULNERABLE "Tom's /credentials lists Harbor Law" || verdict V2 FIXED "Harbor Law absent from Tom's list"

# ---------- V3 ----------
NAME="planted-v3-$MODE"
TOK=$(curl -s -b "$JARS/mallory" -c "$JARS/mallory" "$BASE/credentials/new" | token_from)
{ stamp; echo "## Mallory POST /credentials with credential[company_id]=$HARBOR_CO (Acme's Harbor Law)"
  http mallory -X POST "$BASE/credentials" --data-urlencode "authenticity_token=$TOK" \
    --data-urlencode "credential[name]=$NAME" --data-urlencode "credential[company_id]=$HARBOR_CO" \
    --data-urlencode "credential[secret]=planted-by-mallory"
  echo; echo "## DB check (id | account_id | company_id | company.account_id | name)"
  runner "Credential.where(name: \"$NAME\").each { |c| puts [c.id, c.account_id, c.company_id, c.company.account_id, c.name].join(\" | \") }; puts \"rows=#{Credential.where(name: \"$NAME\").count}\""
} > "$OUT/v3-mallory-plant.txt"
if grep -q '^HTTP/[0-9.]* 422' "$OUT/v3-mallory-plant.txt"; then verdict V3 INCONCLUSIVE "422: request rejected (CSRF?) before reaching the code"
elif grep -q '^rows=0' "$OUT/v3-mallory-plant.txt"; then verdict V3 FIXED "no credential planted under Acme's company"
else verdict V3 VULNERABLE "credential saved under Acme's Harbor Law"; fi
runner "Credential.where(name: \"$NAME\").delete_all" >/dev/null

# ---------- V4 ----------
{ stamp; echo "## Mallory POST /exports ids[]=$HARBOR_CRED"
  RESP=$(http mallory -X POST "$BASE/exports" -d "ids[]=$HARBOR_CRED"); echo "$RESP"
  LOC=$(echo "$RESP" | grep -i '^location:' | awk '{print $2}' | tr -d '\r')
  echo; echo "## GET $LOC (note: no cookie sent; the file is public)"
  [ -n "$LOC" ] && curl -s -i "$LOC"
} > "$OUT/v4-export.txt"
grep -q "$SECRET\|Bk-Hb-2218!" "$OUT/v4-export.txt" && verdict V4 VULNERABLE "Acme secrets in Bluepeak's export CSV" || verdict V4 FIXED "export contains no Acme secrets"

# ---------- V5 ----------
BP="bluepeak_$(printf 'b%.0s' {1..39})"
{ stamp; echo "## Bluepeak token GET /api/v1/credentials?company_id=$HARBOR_CO"
  curl -s -i -H "Authorization: Bearer $BP" "$BASE/api/v1/credentials?company_id=$HARBOR_CO"; } > "$OUT/v5-api.txt"
grep -q "$SECRET" "$OUT/v5-api.txt" && verdict V5 VULNERABLE "Bluepeak token got Acme secrets" || verdict V5 FIXED "API returned no Acme data"

# ---------- V6 ----------
# The cache lives in the server process, so it can only be reset by restarting it. A key
# warmed by another tenant within 10 min can flip the "before" result; restart the server first.
{ stamp; echo "## Alice GET / (warms the cache)"; http alice "$BASE/"; echo; echo "## Mallory GET /"; http mallory "$BASE/"; } > "$OUT/v6-dashboard.txt"
http mallory "$BASE/" | grep -q "Acme IT Services" && verdict V6 VULNERABLE "Mallory's dashboard shows Acme IT Services" || verdict V6 FIXED "Mallory sees only Bluepeak stats"

# ---------- V7 ----------
TOK=$(curl -s -b "$JARS/tom" -c "$JARS/tom" "$BASE/profile/edit" | token_from)
{ stamp; echo "## Tom PATCH /profile with user[role]=admin user[account_id]=$BP_ID"
  http tom -X POST "$BASE/profile" --data-urlencode "_method=patch" --data-urlencode "authenticity_token=$TOK" \
    --data-urlencode "user[name]=Tom Tech" --data-urlencode "user[role]=admin" --data-urlencode "user[account_id]=$BP_ID"
  echo; echo "## DB check (role | account_id); Acme is $ACME_ID"
  runner 'u = User.find_by!(email: "tom@acme.test"); puts "tom=#{u.role}|#{u.account_id}"'
} > "$OUT/v7-profile.txt"
if grep -q '^HTTP/[0-9.]* 422' "$OUT/v7-profile.txt"; then verdict V7 INCONCLUSIVE "422: request rejected (CSRF?) before reaching the code"
elif grep -q "^tom=tech|$ACME_ID\$" "$OUT/v7-profile.txt"; then verdict V7 FIXED "role and account_id unchanged"
else verdict V7 VULNERABLE "Tom changed his own role/MSP"; fi
runner "User.find_by!(email: \"tom@acme.test\").update_columns(role: \"tech\", account_id: $ACME_ID)" >/dev/null

# ---------- Tooling ----------
{ stamp; bundle exec brakeman --no-pager --no-exit-on-warn --no-exit-on-error 2>&1; } > "$OUT/brakeman.txt"
{ stamp; bundle exec rspec spec/requests/tenant_isolation_spec.rb spec/requests/tenant_isolation_template_spec.rb 2>&1; } > "$OUT/rspec-tenant.txt"
if [ "$MODE" = after ]; then
  { stamp; bundle exec rspec 2>&1; } > "$OUT/rspec-full.txt"
  { stamp; bin/tenant_guard 2>&1; echo "exit=$?"; } > "$OUT/tenant-guard.txt"
fi

echo
echo "---- $OUT/SUMMARY.txt ----"
{ echo; grep -E '[0-9]+ examples?' "$OUT"/rspec-*.txt; grep -E 'Security Warnings' "$OUT/brakeman.txt"; } | tee -a "$OUT/SUMMARY.txt"
rm -rf "$JARS"

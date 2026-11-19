#!/usr/bin/env bash
# Checks a live Supabase project against what CampusConnect expects.
#
#   scripts/verify_supabase.sh                 # read-only checks, changes nothing
#   scripts/verify_supabase.sh --write-tests   # ALSO creates 2 test users + test rows
#
# Uses only the public key from Config/Secrets.xcconfig.
set -uo pipefail
cd "$(dirname "$0")/.."

cfg=Config/Secrets.xcconfig
[[ -f $cfg ]] || { echo "✘ $cfg missing – run scripts/configure_supabase.sh first"; exit 1; }
URL=$(sed -n 's/^SUPABASE_URL *= *//p' $cfg | sed 's#https:/\$()/#https://#' | tr -d '[:space:]')
KEY=$(sed -n 's/^SUPABASE_ANON_KEY *= *//p' $cfg | tr -d '[:space:]')
[[ -n "$URL" && -n "$KEY" ]] || { echo "✘ $cfg is incomplete"; exit 1; }

pass=0; fail=0
ok()   { echo "  ✔ $1"; pass=$((pass+1)); }
bad()  { echo "  ✘ $1"; fail=$((fail+1)); }
json() { python3 -I -c "import sys,json; d=json.load(sys.stdin); print($1)" 2>/dev/null; }
# req METHOD PATH [TOKEN] [BODY] [EXTRA_HEADER] → sets $code and $body
req() {
  local auth=(); [[ -n "${3:-}" ]] && auth=(-H "Authorization: Bearer $3")
  local ctype="application/json"; [[ "${5:-}" == Content-Type:* ]] && ctype="${5#Content-Type: }"
  local extra=(); [[ -n "${5:-}" && "${5:-}" != Content-Type:* ]] && extra=(-H "$5")
  local data=(); [[ -n "${4:-}" ]] && data=(--data "$4")
  local out; out=$(curl -sS -m 20 -w $'\n%{http_code}' -X "$1" "$URL$2" -H "apikey: $KEY" \
      -H "Content-Type: $ctype" "${auth[@]+"${auth[@]}"}" "${extra[@]+"${extra[@]}"}" "${data[@]+"${data[@]}"}")
  code=${out##*$'\n'}; body=${out%$'\n'*}
}

echo "Project: $URL"
echo "── Connectivity & auth settings"
req GET /auth/v1/settings
if [[ $code == 200 ]]; then
  ok "Auth API reachable with the public key"
  [[ $(echo "$body" | json 'd.get("disable_signup")') == "False" ]] && ok "Email sign-up enabled" || bad "Email sign-up is disabled (Authentication → Providers → Email)"
  [[ $(echo "$body" | json 'd.get("mailer_autoconfirm")') == "True" ]] && ok "'Confirm email' is off (instant sign-in)" \
    || echo "  ! 'Confirm email' is ON – new students must click the email link before signing in"
else
  bad "Auth API returned HTTP $code – check URL/key"; echo "$body" | head -c 300; echo; exit 1
fi

echo "── Schema objects exist and are closed to anonymous visitors"
for rel in profiles posts post_likes events event_registrations lost_found_items feed_posts events_feed lost_found_feed; do
  req GET "/rest/v1/$rel?select=*&limit=1"
  pg=$(echo "$body" | json 'd.get("code","") if isinstance(d,dict) else ""')
  if [[ $code == 401 || $pg == 42501 ]]; then ok "$rel exists, anon access denied"
  elif [[ $code == 404 || $pg == PGRST205 || $pg == 42P01 ]]; then bad "$rel is missing – migration not applied"
  elif [[ $code == 200 ]]; then bad "$rel is readable WITHOUT signing in (anon privileges not revoked)"
  else bad "$rel: unexpected HTTP $code $pg"; fi
done

echo "── Storage buckets"
for b in avatars post-images item-images; do
  req GET "/storage/v1/object/public/$b/__probe__.jpg"
  if echo "$body" | grep -qi "bucket not found"; then bad "bucket '$b' missing"; else ok "bucket '$b' present (public)"; fi
done

if [[ "${1:-}" != "--write-tests" ]]; then
  echo; echo "Read-only checks: $pass passed, $fail failed."
  echo "Run with --write-tests to also verify sign-up, RLS and triggers (creates 2 test users)."
  exit $((fail > 0))
fi

echo "── Write tests (creates test users cc-test-*@example.com)"
# Refuse to start if sign-ups need email confirmation: we'd create unconfirmed
# users and trigger confirmation emails to undeliverable addresses.
req GET /auth/v1/settings
if [[ $(echo "$body" | json 'd.get("mailer_autoconfirm")') != "True" ]]; then
  echo "  ✘ 'Confirm email' is ON – turn it off first (Authentication → Sign In / Providers → Email)."
  echo "    Nothing was created."; exit 1
fi
stamp=$(date +%s); pw="Test${stamp}pw"
signup() {
  req POST /auth/v1/signup "" "{\"email\":\"$1\",\"password\":\"$pw\",\"data\":{\"full_name\":\"$2\",\"department\":\"Computer Science\",\"academic_year\":\"$3\"}}"
  local token; token=$(echo "$body" | json 'd.get("access_token","")')
  echo "$token"
}
uidof() { python3 -I -c 'import sys,json,base64; p=sys.argv[1].split(".")[1]; p+="="*(-len(p)%4); print(json.loads(base64.urlsafe_b64decode(p))["sub"])' "$1"; }

A=$(signup "cc-test-a-$stamp@example.com" "Test Student A" 2)
B=$(signup "cc-test-b-$stamp@example.com" "x" 99)   # deliberately bad metadata
if [[ -z "$A" || -z "$B" ]]; then
  bad "sign-up returned no session (check Dashboard → Authentication → Logs)"; exit 1
fi
ok "two users signed up and received sessions"
UA=$(uidof "$A"); UB=$(uidof "$B")

req GET "/rest/v1/profiles?id=eq.$UB&select=full_name,academic_year" "$B"
[[ $(echo "$body" | json 'd[0]["academic_year"]') == 1 ]] && ok "trigger created profile and sanitised bad metadata ($(echo "$body" | json 'd[0]["full_name"]'))" || bad "profile for user B: $body"

PID=$(python3 -I -c 'import uuid; print(uuid.uuid4())')
req POST /rest/v1/posts "$A" "{\"id\":\"$PID\",\"author_id\":\"$UA\",\"content\":\"verify script post\",\"category\":\"general\"}" "Prefer: return=minimal"
[[ $code == 201 ]] && ok "user A can create a post" || bad "create post: HTTP $code $body"

req POST /rest/v1/posts "$A" "{\"author_id\":\"$UB\",\"content\":\"impersonation\"}" "Prefer: return=minimal"
[[ $code != 201 ]] && ok "user A cannot post as user B (HTTP $code)" || bad "IMPERSONATION POSSIBLE"

req POST /rest/v1/posts "$A" "{\"author_id\":\"$UA\",\"content\":\"pinned\",\"created_at\":\"2099-01-01T00:00:00Z\"}" "Prefer: return=minimal"
[[ $code != 201 ]] && ok "cannot forge created_at (HTTP $code)" || bad "created_at can be forged"

req POST /rest/v1/post_likes "$B" "{\"post_id\":\"$PID\",\"user_id\":\"$UB\"}" "Prefer: return=minimal"
req GET "/rest/v1/feed_posts?id=eq.$PID&select=like_count,liked_by_me" "$B"
[[ $(echo "$body" | json 'd[0]["like_count"]') == 1 && $(echo "$body" | json 'd[0]["liked_by_me"]') == True ]] && ok "like + feed_posts view (like_count, liked_by_me)" || bad "feed view: $body"

req DELETE "/rest/v1/posts?id=eq.$PID" "$B" "" "Prefer: return=representation"
req GET "/rest/v1/posts?id=eq.$PID&select=id" "$A"
[[ $(echo "$body" | json 'len(d)') == 1 ]] && ok "user B cannot delete user A's post" || bad "FOREIGN DELETE POSSIBLE"

req PATCH "/rest/v1/profiles?id=eq.$UA" "$B" '{"bio":"hacked"}' "Prefer: return=representation"
req GET "/rest/v1/profiles?id=eq.$UA&select=bio" "$A"
[[ $(echo "$body" | json 'd[0]["bio"]') != hacked ]] && ok "user B cannot edit user A's profile" || bad "FOREIGN PROFILE EDIT POSSIBLE"

req GET "/rest/v1/events_feed?select=id,capacity,attendee_count&order=starts_at.asc&limit=1" "$A"
EID=$(echo "$body" | json 'd[0]["id"]')
if [[ -n "$EID" ]]; then
  req POST /rest/v1/event_registrations "$A" "{\"event_id\":\"$EID\",\"user_id\":\"$UA\"}" "Prefer: return=minimal"
  [[ $code == 201 ]] && ok "event registration works" || bad "registration: HTTP $code $body"
  req DELETE "/rest/v1/event_registrations?event_id=eq.$EID&user_id=eq.$UA" "$A"
else echo "  ! no events found (sample events migration not applied?)"; fi

req POST "/storage/v1/object/post-images/$UB/probe-$stamp.jpg" "$A" "probe" "Content-Type: image/jpeg"
if [[ $code == 200 ]]; then bad "FOREIGN UPLOAD POSSIBLE"
elif echo "$body" | grep -qi "security\|unauthorized"; then ok "user A cannot upload into user B's storage folder (RLS)"
else bad "foreign upload rejected for an unexpected reason: HTTP $code $body"; fi
req POST "/storage/v1/object/post-images/$UA/probe-$stamp.jpg" "$A" "probe" "Content-Type: image/jpeg"
[[ $code == 200 ]] && ok "user A can upload into their own folder" || bad "own upload: HTTP $code $body"
req DELETE "/storage/v1/object/post-images/$UA/probe-$stamp.jpg" "$A"

req DELETE "/rest/v1/posts?id=eq.$PID" "$A"
[[ $code == 204 ]] && ok "cleanup: test post deleted" || echo "  ! could not delete test post $PID"

echo; echo "Done: $pass passed, $fail failed."
echo "Test users cc-test-a/b-$stamp@example.com remain (public keys can't delete users)."
echo "Remove them in Dashboard → Authentication → Users if you like."
exit $((fail > 0))

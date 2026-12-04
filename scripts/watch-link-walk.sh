#!/usr/bin/env bash
# The live walk of the Apple link (WATCH_PLAN.md, PR4) on a paired iPhone and Apple Watch
# simulator. It drives both real apps with UI tests and checks the phone's database and the
# watch's file between steps. Run it with `just watch-link-walk`, after `just prebuild`.
#
#   PHONE_SIM, WATCH_SIM   simulator names; the two must be paired (xcrun simctl list pairs)
#   LINK_WALK_BUILD        where the phone app is built (default dist/watch-link-walk/phone)
#   SKIP_BUILD=1           reuse the phone app already built there
set -euo pipefail
cd "$(dirname "$0")/.."

PHONE="${PHONE_SIM:-iPhone Air}"
WATCH="${WATCH_SIM:-Apple Watch Series 12 (42mm)}"
PHONE_ID=com.freiolabs.knowme
WATCH_ID=com.freiolabs.knowme.watchkitapp
out="$PWD/dist/watch-link-walk"
build="${LINK_WALK_BUILD:-$out/phone}"
mkdir -p "$out/shots" "$out/logs"

say() { printf '\n== %s\n' "$*"; }
expect() { # got want what
  if [ "$1" = "$2" ]; then echo "ok   $3: $1"; else echo "FAIL $3: got $1, want $2"; exit 1; fi
}

if [ -z "${SKIP_BUILD:-}" ]; then
  say "Building the phone app (log: $out/logs/build.log)"
  xcodebuild -workspace ios/KnowMe.xcworkspace -scheme KnowMe -configuration Release \
    -destination "platform=iOS Simulator,name=$PHONE" -derivedDataPath "$build" build > "$out/logs/build.log" 2>&1 \
    || { grep -E "error:" "$out/logs/build.log" | sort -u | head -20; exit 1; }
fi
app="$build/Build/Products/Release-iphonesimulator/KnowMe.app"
[ -d "$app/Watch/KnowMeWatch.app" ] || { echo "No watch app inside $app"; exit 1; }
/usr/bin/ruby scripts/add-watch-uitests.rb

step=0
run() { # scheme destination class test [RUNNER_VAR=value...]
  local scheme="$1" destination="$2" class="$3" test="$4"; shift 4
  step=$((step + 1))
  local log="$out/logs/$(printf '%02d' "$step")-$test.log"
  local vars=("TEST_RUNNER_SHOTS_DIR=$out/shots")
  for pair in "$@"; do vars+=("TEST_RUNNER_$pair"); done
  if ! env "${vars[@]}" xcodebuild test -project ios/KnowMe.xcodeproj -scheme "$scheme" -destination "$destination" \
      -derivedDataPath "$out/tests" -only-testing:"$scheme/$class/$test" > "$log" 2>&1; then
    grep -E "error:|WALK" "$log" | head -40
    echo "FAIL $test (log: $log)"
    exit 1
  fi
  grep -E "LINK-WALK seconds" "$log" || true
  echo "ok   $test $*"
}
watch() { local test="$1"; shift; run KnowMeWatchUITests "platform=watchOS Simulator,name=$WATCH" LinkWalk "$test" "$@"; }
phone() { local test="$1"; shift; run KnowMePhoneUITests "platform=iOS Simulator,name=$PHONE" PhoneWalk "$test" "$@"; }

phone_rows() { # table
  sqlite3 -readonly "$(xcrun simctl get_app_container "$PHONE" "$PHONE_ID" data)/Documents/SQLite/knowme.db" "select count(*) from $1"
}
watch_state() { # python expression over `s`, the watch's saved state
  python3 -c 'import json,sys; s=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' \
    "$(xcrun simctl get_app_container "$WATCH" "$WATCH_ID" data)/Library/Application Support/knowme-watch.json" "$1"
}
link_log() { # device subsystem
  xcrun simctl spawn "$1" log show --start "$started" --style compact --predicate "subsystem == \"$2\" AND category == \"watchlink\"" 2>/dev/null
}
largest_publish() { # device subsystem
  link_log "$1" "$2" | sed -n 's/.*published \([0-9]*\) bytes.*/\1/p' | sort -n | tail -1
}
phone_publishes() {
  link_log "$PHONE" com.freiolabs.knowme | grep -c "published" || true
}

say "Fresh start: neither app installed"
# Only this run's log lines count.
started="$(date '+%Y-%m-%d %H:%M:%S')"
xcrun simctl bootstatus "$PHONE" -b > /dev/null
xcrun simctl bootstatus "$WATCH" -b > /dev/null
xcrun simctl uninstall "$PHONE" "$PHONE_ID" || true
xcrun simctl uninstall "$WATCH" "$WATCH_ID" || true

say "A watch used alone: 3 moments"
watch testStandalone WATCH_LOGS=3
expect "$(watch_state 'len([c for c in s["outbox"] if c["kind"]=="moment"])')" 3 "moments waiting on the watch"
expect "$(watch_state 's["linked"]')" False "watch linked"

say "The phone app arrives: 5 moments of its own"
xcrun simctl install "$PHONE" "$app"
phone testSetUpAndLog PHONE_LOGS=5
expect "$(phone_rows moments)" 5 "moments on the phone"

say "Scenario 4. Not now: nothing passes"
watch testAskedAndNotNow
phone testOpen
expect "$(phone_rows moments)" 5 "moments on the phone after Not now"
expect "$(phone_publishes)" 0 "documents the phone has published"
expect "$(watch_state 's.get("phone")')" None "phone data on the watch"

say "Scenario 1. Link: 3 on the watch and 5 on the phone become 8 on both"
watch testLinkFromToday
phone testOpen
expect "$(phone_rows moments)" 8 "moments on the phone"
[ "$(phone_publishes)" -ge 1 ] && echo "ok   the phone has now published (so the 0 above was a real 0)" || { echo "FAIL no publish in the phone log"; exit 1; }
expect "$(phone_rows habits)" 1 "habits on the phone (the watch's Alcohol joined the phone's)"
watch testExpectMoments EXPECT_MOMENTS=8
expect "$(watch_state 'len(s["phone"]["moments"])')" 8 "moments the watch holds from the phone"
expect "$(watch_state 'len(s["outbox"])')" 0 "changes still waiting on the watch"

say "Scenario 2. Log on the phone with the watch app closed, then open the watch"
phone testLog PHONE_LOGS=1
expect "$(phone_rows moments)" 9 "moments on the phone"
watch testExpectMoments EXPECT_MOMENTS=9

say "Scenario 3. Log on the watch with the phone app closed, then open the phone"
watch testLogOne
expect "$(watch_state 'len(s["outbox"])')" 1 "changes waiting on the watch"
phone testOpen
expect "$(phone_rows moments)" 10 "moments on the phone"
phone testOpen
expect "$(phone_rows moments)" 10 "moments on the phone after opening it again (there once)"
watch testExpectMoments EXPECT_MOMENTS=10
expect "$(watch_state 'len(s["outbox"])')" 0 "changes still waiting on the watch"

say "Scenario 5. Delete and reinstall the phone app: the watch asks again"
xcrun simctl uninstall "$PHONE" "$PHONE_ID"
xcrun simctl install "$PHONE" "$app"
phone testSetUpAndLog PHONE_LOGS=1 SHOT_NAME=phone-reinstalled
expect "$(phone_rows moments)" 1 "moments on the new phone install"
# The watch opens with nothing new to say, and still reaches the new install.
watch testOpen
phone testOpen
watch testAskedAgainAndLink
expect "$(watch_state 's["linked"]')" True "watch linked again"
phone testOpen
watch testExpectMoments EXPECT_MOMENTS=1 SHOT_NAME=34-after-relink
expect "$(phone_rows moments)" 1 "moments on the new phone install"

say "Size check. A phone with a long history, and a watch with 205 changes waiting"
xcrun simctl terminate "$WATCH" "$WATCH_ID" 2>/dev/null || true
xcrun simctl terminate "$PHONE" "$PHONE_ID" 2>/dev/null || true
phone_db="$(xcrun simctl get_app_container "$PHONE" "$PHONE_ID" data)/Documents/SQLite/knowme.db"
habit="$(sqlite3 -readonly "$phone_db" 'select id from habits limit 1')"
python3 - "$habit" <<'PY' | sqlite3 "$phone_db"
import sys, uuid, datetime
now = datetime.datetime.now(datetime.timezone.utc)
print("BEGIN;")
for i in range(320):
    at = (now - datetime.timedelta(seconds=60 + i)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
    print(f"INSERT INTO moments (id, habit_id, created_at, intensity, context, feelings, outcome, helpers) VALUES ('{uuid.uuid4()}', '{sys.argv[1]}', '{at}', 7, 'social', '[\"celebrating\",\"stressed\"]', 'rode_it_out', '[\"call someone\",\"walk\",\"tea\"]');")
print("COMMIT;")
PY
python3 - "$(xcrun simctl get_app_container "$WATCH" "$WATCH_ID" data)/Library/Application Support/knowme-watch.json" <<'PY'
import json, sys, uuid, datetime
path = sys.argv[1]
s = json.load(open(path))
now = datetime.datetime.now(datetime.timezone.utc)
habit = s["phone"]["habits"][0]["id"]
for i in range(205):
    at = (now - datetime.timedelta(seconds=30 + i)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
    s["outbox"].append({"seq": s["nextSeq"], "kind": "moment", "id": str(uuid.uuid4()), "habit_id": habit, "created_at": at,
                        "intensity": 7, "context": "social", "feelings": ["celebrating", "stressed", "restless"],
                        "outcome": "rode_it_out", "helpers": ["call someone", "walk", "tea"]})
    s["nextSeq"] += 1
json.dump(s, open(path, "w"))
PY
expect "$(phone_rows moments)" 321 "moments on the phone before the exchange"
watch testOpen
phone testOpen
watch testOpen
phone testOpen
watch testOpen
expect "$(phone_rows moments)" 526 "moments on the phone (321 and the watch's 205, in two batches)"
expect "$(watch_state 'len(s["outbox"])')" 0 "changes still waiting on the watch"
expect "$(watch_state 'len(s["phone"]["moments"])')" 300 "moments the watch holds from the phone (the newest 300)"
expect "$(link_log "$PHONE" com.freiolabs.knowme | grep -c "failed" || true)" 0 "failed publishes on the phone"
expect "$(link_log "$WATCH" com.freiolabs.knowme.watchkitapp | grep -c "failed" || true)" 0 "failed publishes on the watch"
echo "     largest document sent: phone $(largest_publish "$PHONE" com.freiolabs.knowme) bytes, watch $(largest_publish "$WATCH" com.freiolabs.knowme.watchkitapp) bytes"

say "All five scenarios and the size check passed. Screenshots: $out/shots"

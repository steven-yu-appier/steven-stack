#!/usr/bin/env bash
# TDD tests with a fake gcloud. Run: bash __tests__/upload-deletable-files.tdd.test.sh
set -u

here=$(cd "$(dirname "$0")" && pwd)
script=${UPLOAD_DELETABLE_FILES_BIN:-$here/../upload-deletable-files.sh}
root='gs://appier-td-autotest/deletable-files'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/site/assets/img"
: > "$work/site/index.html"
: > "$work/site/assets/img/logo.png"
cat > "$work/bin/gcloud" <<'EOF'
#!/bin/sh
printf '%s\n' "config=$CLOUDSDK_ACTIVE_CONFIG_NAME" "$@" >> "$GCLOUD_CALLS"
exit "${GCLOUD_EXIT:-0}"
EOF
chmod +x "$work/bin/gcloud"

failures=0
status=0

run() {
  rm -f "$work/calls"
  env -u CLOUDSDK_ACTIVE_CONFIG_NAME PATH="$work/bin:$PATH" GCLOUD_CALLS="$work/calls" \
    "$script" "$@" > /dev/null 2>&1
  status=$?
}

calls() { printf '%s\n' "$@"; }

check() {
  local name=$1 want_status=$2 want_calls=$3 got_calls
  got_calls=$(cat "$work/calls" 2> /dev/null || true)
  if [ "$status" = "$want_status" ] && [ "$got_calls" = "$want_calls" ]; then
    echo "ok - $name"
  else
    echo "not ok - $name"
    echo "  status: want $want_status, got $status"
    echo "  gcloud: want [$want_calls]"
    echo "          got  [$got_calls]"
    failures=$((failures + 1))
  fi
}

run "$work/site"
check 'folder without sub-folder goes to deletable-files/<folder name>/' 0 \
  "$(calls config=appier storage rsync --recursive '--exclude=^index\.html$' "$work/site" "$root/site" \
    config=appier storage cp --content-type=text/html - "$root/site/index.html")"

run "$work/site" '/my-project-id/v1/'
check 'sub-folder goes under deletable-files/, outer slashes trimmed' 0 \
  "$(calls config=appier storage rsync --recursive '--exclude=^index\.html$' "$work/site" "$root/my-project-id/v1" \
    config=appier storage cp --content-type=text/html - "$root/my-project-id/v1/index.html")"

run "$work/site/assets/img/logo.png" my-project-id
check 'single file keeps its name' 0 \
  "$(calls config=appier storage cp "$work/site/assets/img/logo.png" "$root/my-project-id/logo.png")"

rm -f "$work/calls"
CLOUDSDK_ACTIVE_CONFIG_NAME=other PATH="$work/bin:$PATH" GCLOUD_CALLS="$work/calls" \
  "$script" "$work/site" > /dev/null 2>&1
status=$?
check 'caller gcloud configuration wins over appier' 0 \
  "$(calls config=other storage rsync --recursive '--exclude=^index\.html$' "$work/site" "$root/site" \
    config=other storage cp --content-type=text/html - "$root/site/index.html")"

run
check 'no arguments: usage error, no upload' 2 ''

run "$work/missing"
check 'missing source: error, no upload' 2 ''

for bad in '../outside' 'a/../../b' 'a//b' './a'; do
  run "$work/site" "$bad"
  check "sub-folder '$bad' rejected, no upload" 2 ''
done

export GCLOUD_EXIT=7
run "$work/site"
check 'gcloud failure fails the script' 7 \
  "$(calls config=appier storage rsync --recursive '--exclude=^index\.html$' "$work/site" "$root/site")"
unset GCLOUD_EXIT

[ "$failures" -eq 0 ]

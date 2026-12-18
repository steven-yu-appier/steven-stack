#!/usr/bin/env bash
# TDD tests for stdout path, --help and --status, with fake gcloud and curl.
# Run: bash __tests__/upload-deletable-files-cli.tdd.test.sh
set -u

here=$(cd "$(dirname "$0")" && pwd)
script=${UPLOAD_DELETABLE_FILES_BIN:-$here/../upload-deletable-files.sh}
root='gs://appier-td-autotest/deletable-files'
auth='https://storage.cloud.google.com/appier-td-autotest/deletable-files'
console='https://console.cloud.google.com/storage/browser/appier-td-autotest/deletable-files'
all_permissions='{"permissions": ["storage.objects.list", "storage.objects.create", "storage.objects.delete", "storage.objects.update"]}'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/site" "$work/docs"
: > "$work/site/index.html"
: > "$work/site/my report 報告.html"
: > "$work/docs/readme.txt"
cat > "$work/bin/gcloud" <<'EOF'
#!/bin/sh
echo "config=$CLOUDSDK_ACTIVE_CONFIG_NAME gcloud $*" >> "$CALLS"
case "$*" in
  'config get account') echo "$FAKE_ACCOUNT" ;;
  'auth print-access-token') [ -n "$FAKE_TOKEN" ] && echo "$FAKE_TOKEN" ;;
  *) echo 'gcloud stdout noise' ;;
esac
EOF
cat > "$work/bin/curl" <<'EOF'
#!/bin/sh
cat > /dev/null
for url; do :; done
[ "$url" = "$WANT_URL" ] || { echo "curl: unexpected URL [$url]" >&2; exit 3; }
[ -n "$FAKE_PERMISSIONS" ] && echo "$FAKE_PERMISSIONS"
EOF
chmod +x "$work/bin/gcloud" "$work/bin/curl"

export CALLS="$work/calls"
export WANT_URL='https://storage.googleapis.com/storage/v1/b/appier-td-autotest/iam/testPermissions?permissions=storage.objects.list&permissions=storage.objects.create&permissions=storage.objects.delete&permissions=storage.objects.update'
export FAKE_ACCOUNT=me@appier.com FAKE_TOKEN=secret-token FAKE_PERMISSIONS=$all_permissions
failures=0
status=0

run() {
  rm -f "$CALLS"
  env -u CLOUDSDK_ACTIVE_CONFIG_NAME PATH="$work/bin:$PATH" "$script" "$@" > "$work/out" 2> "$work/err"
  status=$?
}

report() {
  local name=$1 passed=$2
  if [ "$passed" = 1 ]; then
    echo "ok - $name"
  else
    echo "not ok - $name"
    echo "  status: $status"
    sed 's/^/  stdout: /' "$work/out"
    sed 's/^/  stderr: /' "$work/err"
    failures=$((failures + 1))
  fi
}

# stdout must equal want_stdout exactly.
check_stdout() {
  local name=$1 want_status=$2 want_stdout=$3 passed=0
  [ "$status" = "$want_status" ] && [ "$(cat "$work/out")" = "$want_stdout" ] && passed=1
  report "$name" "$passed"
}

# stdout + stderr must contain every given text.
check_has() {
  local name=$1 want_status=$2 passed=1 text
  shift 2
  [ "$status" = "$want_status" ] || passed=0
  for text in "$@"; do
    cat "$work/out" "$work/err" | grep -qF -- "$text" || passed=0
  done
  report "$name" "$passed"
}

# stdout alone must contain every given text; a text may span lines.
check_stdout_has() {
  local name=$1 want_status=$2 passed=1 text stdout
  shift 2
  [ "$status" = "$want_status" ] || passed=0
  stdout=$(cat "$work/out")
  for text in "$@"; do
    [[ $stdout == *"$text"* ]] || passed=0
  done
  report "$name" "$passed"
}

check_no_calls() {
  [ -e "$CALLS" ] && { echo "not ok - $1 must not call gcloud"; failures=$((failures + 1)); }
}

run "$work/site/index.html" my-project-id
check_stdout 'file upload prints its gs:// path and URL on stdout' 0 "$root/my-project-id/index.html
$auth/my-project-id/index.html"

run "$work/site" my-project-id
check_stdout 'folder with index.html prints its gs:// path and index.html URL' 0 "$root/my-project-id/
$auth/my-project-id/index.html"

run "$work/docs" my-project-id
check_stdout 'folder without index.html prints the Console folder URL' 0 "$root/my-project-id/
$console/my-project-id"

run "$work/site"
check_stdout 'folder without sub-folder uses the folder name' 0 "$root/site/
$auth/site/index.html"

cd "$work/site" || exit 1
run .
cd "$here" || exit 1
check_stdout '"." uses the current folder name' 0 "$root/site/
$auth/site/index.html"

run "$work/site/index.html"
check_has 'file without sub-folder: error' 2 'Sub-folder is required'
check_no_calls 'file without sub-folder'

run "$work/site" /
check_has 'sub-folder "/": error' 2 'Sub-folder is required'
check_no_calls 'sub-folder "/"'

run "$work/site/my report 報告.html" 'a b'
check_stdout 'URL is percent-encoded' 0 "$root/a b/my report 報告.html
$auth/a%20b/my%20report%20%E5%A0%B1%E5%91%8A.html"

for option in --help -h; do
  run "$option"
  check_has "$option prints the guide" 0 'Usage:' "$(basename "$script") --status" 'Exit codes' "$root"
  check_no_calls "$option"
done

mkdir -p "$work/no-bash"
env -u CLOUDSDK_ACTIVE_CONFIG_NAME PATH="$work/no-bash" "$script" --help > "$work/out" 2> "$work/err"
status=$?
check_has 'bash not on PATH: exit 127' 127 'bash'

run --status
check_has '--status ready: account, token and permissions OK' 0 'appier' "$FAKE_ACCOUNT" 'Ready'

mkdir -p "$work/no-gcloud"
ln -s "$(command -v bash)" "$(command -v basename)" "$work/no-gcloud/"
rm -f "$CALLS"
env -u CLOUDSDK_ACTIVE_CONFIG_NAME PATH="$work/no-gcloud" "$script" --status > "$work/out" 2> "$work/err"
status=$?
check_stdout_has '--status without gcloud: install steps on stdout' 3 'Not ready' \
  '# 1. Install the Google Cloud CLI: https://cloud.google.com/sdk/docs/install' \
  $'# 2. Create the gcloud configuration (skip if it exists)\n  gcloud config configurations create appier --no-activate' \
  $'# 4. Check again\n  '"$(basename "$script") --status"

FAKE_ACCOUNT='' run --status
check_stdout '--status without account: each command on its own line' 3 'Configuration: appier
Not ready: no account in gcloud configuration "appier".

To fix it:
  # 1. Create the gcloud configuration (skip if it exists)
  gcloud config configurations create appier --no-activate

  # 2. Log in (a human must do this; it opens a browser)
  CLOUDSDK_ACTIVE_CONFIG_NAME=appier gcloud auth login <you>@appier.com

  # 3. Check again
  '"$(basename "$script")"' --status'

FAKE_TOKEN='' run --status
check_stdout_has '--status without access token: login step on stdout' 3 'Not ready' \
  $'# 1. Log in (a human must do this; it opens a browser)\n  CLOUDSDK_ACTIVE_CONFIG_NAME=appier gcloud auth login '"$FAKE_ACCOUNT" \
  '# 2. Check again'

FAKE_PERMISSIONS='{"permissions": ["storage.objects.list", "storage.objects.create", "storage.objects.update"]}' run --status
check_stdout_has '--status missing a permission: ask-owner step on stdout' 3 'Not ready' \
  'storage.objects.delete' '# 1. Ask the bucket owner' '# 2. Check again'

FAKE_PERMISSIONS='' run --status
check_stdout_has '--status permission check request fails: network step on stdout' 3 'Not ready' \
  '# 1. Check your network' '# 2. Check again'

run --status extra
check_has '--status with extra arguments: usage error' 2 'Usage:'

[ "$failures" -eq 0 ]

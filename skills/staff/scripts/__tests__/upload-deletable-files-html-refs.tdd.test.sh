#!/usr/bin/env bash
# TDD tests: a folder's index.html is uploaded with local paths rewritten to browser URLs.
# Run: bash __tests__/upload-deletable-files-html-refs.tdd.test.sh
set -u

here=$(cd "$(dirname "$0")" && pwd)
script=${UPLOAD_DELETABLE_FILES_BIN:-$here/../upload-deletable-files.sh}
root='gs://appier-td-autotest/deletable-files'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/site/img" "$work/site/css" "$work/site/js" "$work/docs"
printf 'PNGDATA' > "$work/site/img/a.png"
printf 'body{}' > "$work/site/css/app.css"
printf 'x=1' > "$work/site/js/app.js"
printf 'SECRET' > "$work/secret.png"
: > "$work/docs/readme.txt"
cat > "$work/site/index.html" <<'EOF'
<link rel="stylesheet" href="css/app.css">
<script src="js/app.js"></script>
<img src="img/a.png"><img src="img/a.png">
<img src="https://example.com/x.png">
<img src="../secret.png">
<img src="missing.png">
<a href="img/a.png">open</a>
EOF
cp "$work/site/index.html" "$work/original.html"
# Fake gcloud: log every call; save what "storage cp -" reads from stdin.
cat > "$work/bin/gcloud" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" >> "$GCLOUD_CALLS"
[ "$1 $2" = 'storage cp' ] && cat > "$UPLOADED"
exit 0
EOF
chmod +x "$work/bin/gcloud"

failures=0

run() {
  rm -f "$work/calls" "$work/uploaded"
  env -u CLOUDSDK_ACTIVE_CONFIG_NAME PATH="$work/bin:$PATH" GCLOUD_CALLS="$work/calls" \
    UPLOADED="$work/uploaded" "$script" "$@" > /dev/null 2>&1
}

check() {
  if [ "$2" = 1 ]; then
    echo "ok - $1"
  else
    echo "not ok - $1"
    failures=$((failures + 1))
  fi
}

run "$work/site" my-project-id
want_calls="storage
rsync
--recursive
--exclude=^index\.html$
$work/site
$root/my-project-id
storage
cp
--content-type=text/html
-
$root/my-project-id/index.html"
[ "$(cat "$work/calls" 2> /dev/null)" = "$want_calls" ]
check 'folder with index.html: rsync skips index.html, then index.html is streamed' "$((!$?))"

uploaded=$(cat "$work/uploaded" 2> /dev/null)
prefix='https://storage.cloud.google.com/appier-td-autotest/deletable-files/my-project-id/'
[ "$uploaded" = "<link rel=\"stylesheet\" href=\"${prefix}css/app.css\">
<script src=\"${prefix}js/app.js\"></script>
<img src=\"${prefix}img/a.png\"><img src=\"${prefix}img/a.png\">
<img src=\"https://example.com/x.png\">
<img src=\"../secret.png\">
<img src=\"missing.png\">
<a href=\"img/a.png\">open</a>" ]
check 'local src and <link href> become browser URLs; URLs, ../, missing files and <a href> are kept' "$((!$?))"

cmp -s "$work/site/index.html" "$work/original.html"
check 'local index.html is not changed' "$((!$?))"

run "$work/docs" my-project-id
[ "$(cat "$work/calls" 2> /dev/null)" = "storage
rsync
--recursive
$work/docs
$root/my-project-id" ]
check 'folder without index.html: plain rsync only' "$((!$?))"

mkdir -p "$work/refs"
printf 'ICO' > "$work/refs/favicon.ico"
printf '<link rel="icon" href="favicon.ico">' > "$work/refs/index.html"
run "$work/refs" my-project-id
[ "$(cat "$work/uploaded" 2> /dev/null)" = "<link rel=\"icon\" href=\"${prefix}favicon.ico\">" ]
check 'any local file type is rewritten' "$((!$?))"

printf '<img src="./favicon.ico"><img src="a/./favicon.ico">' > "$work/refs/index.html"
mkdir -p "$work/refs/a"
cp "$work/refs/favicon.ico" "$work/refs/a/favicon.ico"
run "$work/refs" my-project-id
[ "$(cat "$work/uploaded" 2> /dev/null)" = "<img src=\"${prefix}favicon.ico\"><img src=\"a/./favicon.ico\">" ]
check 'leading ./ is dropped; a /./ inside the path is kept as is' "$((!$?))"

mkdir -p "$work/refs/my img"
printf 'PNGDATA' > "$work/refs/my img/圖.png"
printf '<img src="my img/圖.png">' > "$work/refs/index.html"
run "$work/refs" team/報告
[ "$(cat "$work/uploaded" 2> /dev/null)" = '<img src="https://storage.cloud.google.com/appier-td-autotest/deletable-files/team/%E5%A0%B1%E5%91%8A/my%20img/%E5%9C%96.png">' ]
check 'nested sub-folder, spaces and non-ASCII characters are percent-encoded' "$((!$?))"

# A report embeds base64 images of about 200 KB each. bash 3.2 is quadratic on long strings,
# so expanding a data: ref used to take about 20 s for one image like this.
data=$(head -c 150000 /dev/zero | base64 | tr -d '\n')
printf '<img src="data:image/png;base64,%s"><img src="favicon.ico">' "$data" > "$work/refs/index.html"
SECONDS=0
run "$work/refs" my-project-id
elapsed=$SECONDS
[ "$(cat "$work/uploaded" 2> /dev/null)" = "<img src=\"data:image/png;base64,$data\"><img src=\"${prefix}favicon.ico\">" ] && [ "$elapsed" -lt 5 ]
check 'a large data: image is kept as is, skipped quickly, and local refs are still rewritten' "$((!$?))"

[ "$failures" -eq 0 ]

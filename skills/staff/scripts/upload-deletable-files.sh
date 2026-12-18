#!/usr/bin/env bash
# Upload manual files to the team's shared bucket, always under deletable-files/.
#
# Usage: upload-deletable-files.sh <folder> [sub-folder] | <file> <sub-folder> | --status | --help
#   folder → its contents, with sub-folders → deletable-files/<sub-folder or folder name>/
#   file   → deletable-files/<sub-folder>/<file name>
#   folder index.html → uploaded with local src and <link href> paths rewritten to browser URLs
#   stdout → the gs:// path, then a browser URL
#
# Auth: gcloud configuration "appier" unless CLOUDSDK_ACTIVE_CONFIG_NAME is set.
# Clean up: gcloud storage rm -r gs://appier-td-autotest/deletable-files/<sub-folder>/
set -euo pipefail

readonly BUCKET='appier-td-autotest'
readonly ROOT="gs://$BUCKET/deletable-files"
readonly PERMISSIONS='storage.objects.list storage.objects.create storage.objects.delete storage.objects.update'
readonly AUTH_URL='https://storage.cloud.google.com'
readonly CONSOLE_URL='https://console.cloud.google.com/storage/browser'
name=$(basename "$0")

fail() {
  echo "$1" >&2
  exit 2
}

# Print why --status failed and the setup steps to fix it, then exit 3.
# A step is "description", or "description" + newline + command lines.
not_ready() {
  local step line n=0
  echo "Not ready: $1"
  echo
  echo 'To fix it:'
  shift
  for step in "$@" "Check again"$'\n'"$name --status"; do
    n=$((n + 1))
    [ $n -eq 1 ] || echo
    echo "  # $n. ${step%%$'\n'*}"
    [[ $step == *$'\n'* ]] || continue
    while IFS= read -r line; do
      echo "  $line"
    done <<< "${step#*$'\n'}"
  done
  exit 3
}

# Percent-encode an object path for URLs; keep "/" and unreserved characters.
encode_url_path() {
  local LC_ALL=C path=$1 encoded='' char byte hex i
  for ((i = 0; i < ${#path}; i++)); do
    char=${path:i:1}
    case $char in
      [A-Za-z0-9._~/-]) encoded+=$char ;;
      *)
        printf -v byte '%d' "'$char"
        # Mask: bash 3.2 (macOS) sign-extends bytes >= 0x80.
        printf -v hex '%%%02X' $((byte & 255))
        encoded+=$hex
        ;;
    esac
  done
  printf '%s' "$encoded"
}

# Print <folder>/index.html with local src="…" and <link href="…"> paths as full browser URLs.
# The browser URL encodes "/" in the object name, so relative paths cannot load there.
rewrite_html_refs() {
  local LC_ALL=C folder=$1 object_dir=$2 html ref path rewritten
  html=$(cat -- "$folder/index.html" && printf x)
  html=${html%x}
  while IFS= read -r ref; do
    # Skip inline data before any expansion: bash 3.2 is quadratic on long strings.
    case $ref in *\"data:*) continue ;; esac
    path=${ref%\"}
    path=${path##*\"}
    path=${path#./}
    # Only files inside the folder: no URL, absolute path, "." or "..".
    case "/$path/" in
      *:* | *//* | */./* | */../*) continue ;;
    esac
    [ -f "$folder/$path" ] || continue
    rewritten="${ref%\"*\"}\"$AUTH_URL/$(encode_url_path "$object_dir/$path")\""
    html=${html//"$ref"/"$rewritten"}
  done < <(grep -oE '(<link[[:space:]][^>]*href|src)="[^"]*"' "$folder/index.html" | sort -u)
  printf '%s' "$html"
}

print_help() {
  cat <<EOF
$name: upload a local file or folder to the team's shared bucket,
always under $ROOT/<sub-folder>/.

Usage:
  $name <folder> [sub-folder]   Upload a folder's contents. sub-folder defaults to the folder name.
  $name <file> <sub-folder>     Upload one file. sub-folder is required.
  $name --status                Check gcloud, account, access token and bucket permissions.
  $name --help                  Show this guide.

Steps for agents and scripts:
  1. Run "$name --status". Upload only if it exits 0.
     Exit 3: stdout says what is wrong and lists the setup steps. Show them to a human;
     "gcloud auth login" opens a browser, so an agent cannot do it.
  2. Run "$name <file-or-folder> [sub-folder]".
     Stdout is exactly two lines. Progress and messages go to stderr.
       line 1  gs:// path of the upload
       line 2  browser URL; opening it needs a Google login with access to the bucket

Where files go (ROOT = $ROOT):
  $name ./my-folder                    -> ROOT/my-folder/
  $name ./my-folder my-project-id      -> ROOT/my-project-id/
  $name ./a.png my-project-id/images   -> ROOT/my-project-id/images/a.png

Browser URL (line 2):
  file                       -> $AUTH_URL/$BUCKET/deletable-files/<sub-folder>/<file name>
  folder with index.html     -> $AUTH_URL/$BUCKET/deletable-files/<sub-folder>/index.html
  folder without index.html  -> $CONSOLE_URL/$BUCKET/deletable-files/<sub-folder>
  Special characters in the path are percent-encoded.

Rules:
  - Nothing lands directly in ROOT/: a folder defaults to its own name, a file needs a sub-folder.
  - A folder uploads its contents with sub-directories.
  - A folder's top-level index.html has local paths in src="..." and <link href="..."> rewritten
    to full browser URLs, because relative paths do not load at the browser URL.
    The local index.html is not changed.
  - Same-name files are overwritten. Remote files missing locally are kept.
  - Leading and trailing "/" in sub-folder are trimmed; ".", ".." or "//" are rejected.
  - The bucket is shared by the team. Never upload passwords, keys or other secrets.
  - Objects are deleted automatically 30 days after upload and cannot be recovered.

Auth:
  Uses gcloud configuration "appier", or CLOUDSDK_ACTIVE_CONFIG_NAME when set.
  One-time setup by a human (login opens a browser):
    gcloud config configurations create appier --no-activate
    CLOUDSDK_ACTIVE_CONFIG_NAME=appier gcloud auth login <you>@appier.com

Clean up:
  CLOUDSDK_ACTIVE_CONFIG_NAME=appier gcloud storage rm -r ROOT/<sub-folder>/

Exit codes:
  0  Upload done, or --status is ready.
  2  Invalid input. Nothing was uploaded.
  3  --status is not ready. Stdout lists the setup steps.
  *  Any other code comes from gcloud.
EOF
}

check_status() {
  local config=$CLOUDSDK_ACTIVE_CONFIG_NAME account token query granted permission
  local nl=$'\n'
  local create="Create the gcloud configuration (skip if it exists)${nl}gcloud config configurations create $config --no-activate"
  local login="Log in (a human must do this; it opens a browser)${nl}CLOUDSDK_ACTIVE_CONFIG_NAME=$config gcloud auth login"
  echo "Configuration: $config"
  command -v gcloud > /dev/null ||
    not_ready 'gcloud is not installed.' \
      'Install the Google Cloud CLI: https://cloud.google.com/sdk/docs/install' "$create" "$login <you>@appier.com"
  account=$(gcloud config get account 2> /dev/null) || true
  [ -n "$account" ] || not_ready "no account in gcloud configuration \"$config\"." "$create" "$login <you>@appier.com"
  echo "Account: $account"
  token=$(gcloud auth print-access-token 2> /dev/null) ||
    not_ready "cannot get an access token for $account; the login expired or was revoked." "$login $account"
  echo "Access token: OK"
  # shellcheck disable=SC2086 # split PERMISSIONS into words
  query=$(printf '&permissions=%s' $PERMISSIONS)
  # Pass the token on stdin so it stays out of the process list.
  granted=$(printf 'Authorization: Bearer %s\n' "$token" | curl -sS --fail -H @- \
    "https://storage.googleapis.com/storage/v1/b/$BUCKET/iam/testPermissions?${query#&}") ||
    not_ready "cannot check permissions on gs://$BUCKET." 'Check your network connection and that curl is installed.'
  for permission in $PERMISSIONS; do
    [[ $granted == *"\"$permission\""* ]] ||
      not_ready "$account is missing $permission on gs://$BUCKET." \
        "Ask the bucket owner to grant $account these permissions on gs://$BUCKET: $PERMISSIONS"
  done
  echo "Permissions: $PERMISSIONS"
  echo "Ready to upload to $ROOT/"
}

export CLOUDSDK_ACTIVE_CONFIG_NAME=${CLOUDSDK_ACTIVE_CONFIG_NAME:-appier}
usage="Usage: $name <folder> [sub-folder] | <file> <sub-folder> | --status | --help"
case "${1:-}" in
  -h | --help)
    print_help
    exit 0
    ;;
  --status)
    [ $# -eq 1 ] || fail "$usage"
    check_status
    exit 0
    ;;
esac

[ $# -ge 1 ] && [ $# -le 2 ] || fail "$usage"
source_path=$1
[ -e "$source_path" ] || fail "Not found: $source_path"

sub_folder=${2-}
# A folder defaults to its own name, so nothing lands directly in deletable-files/.
if [ $# -eq 1 ] && [ -d "$source_path" ]; then
  sub_folder=$(basename "$(CDPATH='' cd -- "$source_path" && pwd)")
fi
sub_folder=$(printf '%s' "$sub_folder" | sed -E 's#^/+##; s#/+$##')
[ -n "$sub_folder" ] || fail "Sub-folder is required: nothing may land directly in $ROOT/. $usage"
# Keep every upload inside deletable-files/.
case "/$sub_folder/" in
  *//* | */./* | */../*) fail "Invalid sub-folder: $sub_folder" ;;
esac
destination=$ROOT/$sub_folder
object_prefix=${destination#gs://}

# Stdout: the gs:// path, then a browser URL (needs Google login). Nothing else.
if [ -d "$source_path" ]; then
  uploaded=$destination/
  if [ -f "$source_path/index.html" ]; then
    gcloud storage rsync --recursive '--exclude=^index\.html$' "$source_path" "$destination" >&2
    rewrite_html_refs "$source_path" "$object_prefix" |
      gcloud storage cp --content-type=text/html - "$destination/index.html" >&2
    url=$AUTH_URL/$(encode_url_path "$object_prefix/index.html")
  else
    gcloud storage rsync --recursive "$source_path" "$destination" >&2
    url=$CONSOLE_URL/$(encode_url_path "$object_prefix")
  fi
else
  uploaded=$destination/$(basename "$source_path")
  gcloud storage cp "$source_path" "$uploaded" >&2
  url=$AUTH_URL/$(encode_url_path "${uploaded#gs://}")
fi
echo "Uploaded $source_path to:" >&2
echo "$uploaded"
echo "$url"

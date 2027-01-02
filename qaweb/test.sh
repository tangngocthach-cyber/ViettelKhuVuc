#!/usr/bin/env bash
# Isolated integration suite. Never point this server at the application's real document root.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
tmp=$(mktemp -d)
pid=''
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || :; wait "$pid" 2>/dev/null || :; fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
root="$tmp/site"
mkdir -p "$root" build/web-preview
if [[ -n $(find web -type l -print -quit) ]]; then
  echo 'Refusing to follow links outside the fixture directory.' >&2
  exit 1
fi
cp -R web/. "$root/"
cp qaweb/{functions.php,header.php,footer.php,fixtures.sql} "$root/includes/"
mkdir -p "$root/assets/documents" "$root/assets/vendor/cong-cu/xlsx" "$root/assets/fontawesome/css"
cp node_modules/bootstrap/dist/css/bootstrap.min.css "$root/assets/"
cp node_modules/@fortawesome/fontawesome-free/css/all.min.css "$root/assets/fontawesome/css/"
cp -R node_modules/@fortawesome/fontawesome-free/webfonts "$root/assets/fontawesome/"
cp node_modules/xlsx/dist/xlsx.full.min.js "$root/assets/vendor/cong-cu/xlsx/"
node qaweb/seed.cjs "$root"
find "$root" -name '*.php' -print0 | xargs -0 -n1 php -l
php -r 'if (!extension_loaded("pdo_sqlite") || !extension_loaded("mbstring")) exit(1);'
port=$(node -e 'let s=require("net").createServer(); s.listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})')
export VKV_LOCAL_QA=1
php -d display_errors=0 -d log_errors=1 -d error_reporting=-1 -S "127.0.0.1:$port" -t "$root" >"$tmp/server.log" 2>&1 &
pid=$!
result=0
node qaweb/run.cjs "$port" "$root" || result=$?
if grep -E 'PHP (Fatal error|Warning|Notice|Parse error|Deprecated)' "$tmp/server.log"; then result=1; fi
if [[ "$result" != 0 ]]; then tail -90 "$tmp/server.log" >&2; fi
exit "$result"

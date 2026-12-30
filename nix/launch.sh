# shellcheck shell=bash
set -eu
: "${revision:?}" "${system:?}" "${sourceFlake:?}" "${tools:?}" "${caBundle:?}"

cache=${XDG_CACHE_HOME:-${HOME:-}/.cache}/mai-schedule/bin
binary=$cache/$revision-$system

fetch_release() (
  umask 077
  export PATH="$tools:$PATH"
  local url="https://github.com/acup1/mai-schedule/releases/download/build-$revision"
  local asset="mai-schedule-$system.gz"
  local tmp
  mkdir -p "$cache" || return 1
  tmp=$(mktemp -d "$cache/.download.XXXXXXXX") || return 1
  trap 'rm -rf -- "$tmp"' EXIT

  download() {
    curl -qfsSL --proto '=https' --connect-timeout 4 --max-time 25 \
      --cacert "${NIX_SSL_CERT_FILE:-${SSL_CERT_FILE:-$caBundle}}" "$url/$1" -o "$tmp/$1"
  }
  download SHA256SUMS || return 1
  local hash file expected=
  while read -r hash file; do
    if [[ $file == "$asset" ]]; then expected=$hash; fi
  done < "$tmp/SHA256SUMS"
  [[ $expected =~ ^[0-9a-f]{64}$ ]] || return 1
  download "$asset" || return 1
  local actual
  actual=$(sha256sum < "$tmp/$asset") || return 1
  [[ ${actual%% *} == "$expected" ]] || return 1
  gzip -dc "$tmp/$asset" > "$tmp/program" || return 1
  chmod 700 "$tmp/program" || return 1
  "$tmp/program" --help >/dev/null || return 1
  mv -f "$tmp/program" "$binary"
)

if [[ -x $binary ]] || fetch_release; then
  exec "$binary" "$@"
fi

echo "Не удалось загрузить или проверить релиз для $system. Собираю из исходников…" >&2
exec nix --extra-experimental-features 'nix-command flakes' run "$sourceFlake#from-source" -- "$@"

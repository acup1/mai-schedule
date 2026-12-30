#!/usr/bin/env bash
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_CACHE_HOME="$work/cache with spaces"
export revision=abc system=x86_64-linux sourceFlake=path:/test tools="$work" caBundle=/dev/null
export PATH="$work:$PATH"

# Simulate GitHub and Nix, keeping the real checksum, decompression and exec.
cat > "$work/curl" <<'SH'
#!/usr/bin/env bash
set -eu
while [[ $1 != https:* ]]; do shift; done
[[ $1 == "https://github.com/acup1/mai-schedule/releases/download/build-$revision/"* ]]
[[ -f $tools/${1##*/} ]] || exit 22
cp "$tools/${1##*/}" "$3"
SH
cat > "$work/nix" <<'SH'
#!/usr/bin/env bash
set -eu
[[ $3 == run && $4 == path:/test#from-source && $5 == -- ]]
printf 'source <%s> <%s>\n' "$6" "$7"
SH
chmod +x "$work/curl" "$work/nix"

launch() { bash nix/launch.sh raw 'group name'; }
asset="$work/mai-schedule-$system.gz"
gzip -c > "$asset" <<'SH'
#!/bin/sh
echo "release <$1> <$2>"
SH
(cd "$work" && sha256sum "mai-schedule-$system.gz") > "$work/SHA256SUMS"
[[ $(launch) == 'release <raw> <group name>' ]]
printf 'corrupt' > "$asset"
[[ $(launch) == 'release <raw> <group name>' ]]
revision=def
[[ $(launch) == 'source <raw> <group name>' ]]
system=aarch64-darwin
[[ $(launch) == 'source <raw> <group name>' ]]
rm "$work/SHA256SUMS"
[[ $(launch) == 'source <raw> <group name>' ]]

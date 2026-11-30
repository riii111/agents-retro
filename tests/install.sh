#!/usr/bin/env bash
set -euo pipefail

version=${1:?Set the fixture version}
package=${2:?Set the path to the built archive}
case "$(uname -s)" in
  Darwin) target=darwin-arm64 ;;
  Linux) target=linux-x86_64 ;;
esac
archive="agents-retro-$target.tar.gz"
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/bin" "$fixture/download" "$fixture/home/.local/bin"
export FIXTURE="$fixture" FIXTURE_VERSION="$version" HOME="$fixture/home"
cat > "$fixture/bin/curl" <<'SH'
#!/usr/bin/env bash
set -eu
while (( $# > 1 )); do
  if [[ "$1" == -o ]]; then output=$2; shift; fi
  shift
done
case "$1" in
  https://github.com/riii111/agents-retro/releases/latest)
    printf 'https://github.com/riii111/agents-retro/releases/tag/v%s' "$FIXTURE_VERSION" ;;
  "https://github.com/riii111/agents-retro/releases/download/v$FIXTURE_VERSION/"*)
    cp "$FIXTURE/download/${1##*/}" "$output" ;;
  *) exit 1 ;;
esac
SH
chmod +x "$fixture/bin/curl"
export PATH="$fixture/bin:$PATH"
checksum() { (cd "$fixture/download" && shasum -a 256 "$archive" > "$archive.sha256"); }

destination="$HOME/.local/bin/agents-retro"
printf 'old binary\n' > "$destination"
cp "$package" "$fixture/download/$archive"
checksum
bash scripts/install.sh
[[ "$("$destination" --version)" == "$version" ]]
cp "$destination" "$fixture/installed"

fails_without_replacing() {
  if bash scripts/install.sh 2>"$fixture/error"; then return 1; fi
  grep -F "$1" "$fixture/error"
  cmp "$fixture/installed" "$destination"
}

printf 'bad archive\n' > "$fixture/download/$archive"
fails_without_replacing 'Archive checksum mismatch'
rm "$fixture/download/$archive"
fails_without_replacing 'Could not download'

printf '#!/bin/sh\nprintf "0.0.0\\n"\n' > "$fixture/agents-retro"
chmod +x "$fixture/agents-retro"
tar -C "$fixture" -czf "$fixture/download/$archive" agents-retro
checksum
fails_without_replacing 'Version mismatch'

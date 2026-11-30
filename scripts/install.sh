#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'agents-retro: %s\n' "$*" >&2
  exit 1
}

case "$(uname -s):$(uname -m)" in
  Darwin:arm64) target=darwin-arm64 ;;
  Linux:x86_64) target=linux-x86_64 ;;
  *) fail 'Prebuilt binaries support Apple Silicon macOS and glibc-based x86_64 Linux.' ;;
esac

base=https://github.com/riii111/agents-retro/releases
latest=$(curl --proto '=https' -fsSLI -o /dev/null -w '%{url_effective}' "$base/latest") ||
  fail 'Could not resolve the latest release.'
tag=${latest#"$base/tag/"}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Unexpected release URL: $latest"

bin_dir=$HOME/.local/bin
tmpdir=$(mktemp -d)
staged=
cleanup() {
  rm -rf -- "$tmpdir"
  if [[ -n "$staged" ]]; then rm -f -- "$staged"; fi
}
trap cleanup EXIT
cd "$tmpdir"

archive="agents-retro-$target.tar.gz"
for file in "$archive" "$archive.sha256"; do
  curl --proto '=https' -fsSL -o "$file" "$base/download/$tag/$file" ||
    fail "Could not download $file for $tag. If the release was just published, try again after the assets appear."
done

read -r expected filename extra < "$archive.sha256" || fail 'Could not read the checksum.'
[[ "$expected" =~ ^[0-9a-f]{64}$ && "$filename" == "$archive" && -z "$extra" ]] ||
  fail 'The checksum does not identify the downloaded archive.'
if command -v sha256sum >/dev/null 2>&1; then
  actual=$(sha256sum "$archive")
else
  actual=$(shasum -a 256 "$archive")
fi
[[ "${actual%% *}" == "$expected" ]] || fail 'Archive checksum mismatch.'

tar -xzf "$archive" agents-retro
[[ -f agents-retro && ! -L agents-retro ]] || fail 'The archive did not contain a regular binary.'
version=$(./agents-retro --version) || fail 'The downloaded binary could not start.'
[[ "$version" == "${tag#v}" ]] || fail "Version mismatch: release is $tag, binary reports $version."

mkdir -p "$bin_dir"
destination="$bin_dir/agents-retro"
[[ ! -d "$destination" ]] || fail "$destination is a directory."
staged=$(mktemp "$bin_dir/.agents-retro.XXXXXXXX")
install -m 755 agents-retro "$staged"
mv -f -- "$staged" "$destination"
staged=
printf 'Installed agents-retro %s to %s\n' "$version" "$destination"

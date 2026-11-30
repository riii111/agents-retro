#!/usr/bin/env bash
set -euo pipefail

tag=${1:?Set the release tag}
asset=${2:?Set the output archive path}
if [[ ! "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf 'Expected release tag vMAJOR.MINOR.PATCH, got %s\n' "$tag" >&2
  exit 1
fi

expected=${tag#v}
manifest_version=$(sed -n 's/^version = "\([^"]*\)"$/\1/p' moon.mod)
if [[ "$manifest_version" != "$expected" ]]; then
  printf 'Release version mismatch: tag=%s, moon.mod=%s\n' "$tag" "$manifest_version" >&2
  exit 1
fi

os=$(uname -s)
if [[ "$os" == Linux ]]; then
  # Use the pinned MoonBit toolchain from Nix, but link with the Ubuntu runner's C compiler and libc.
  moon_bin=$(command -v moon)
  env -u CC -u CXX -u CFLAGS -u CPPFLAGS -u CXXFLAGS -u LDFLAGS \
    -u LIBRARY_PATH -u LD_LIBRARY_PATH -u CPATH -u C_INCLUDE_PATH \
    PATH="/usr/bin:/bin:$PATH" "$moon_bin" build --target native --release
else
  moon build --target native --release
fi

binary=_build/native/release/build/cmd/main/main.exe
if [[ "$os" == Linux ]]; then
  program_headers=$(readelf --program-headers "$binary")
  dynamic_tags=$(readelf --dynamic "$binary")
  if [[ "$program_headers" == *"/nix/store/"* || "$dynamic_tags" == *"/nix/store/"* ]]; then
    printf 'Linux release binary still depends on a Nix store path\n' >&2
    exit 1
  fi
fi

tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
mkdir "$tmpdir/package" "$tmpdir/extracted"
cp "$binary" "$tmpdir/package/agents-retro"
tar -C "$tmpdir/package" -czf "$tmpdir/package.tar.gz" agents-retro
tar -C "$tmpdir/extracted" -xzf "$tmpdir/package.tar.gz"
binary_version=$(env -i HOME="$tmpdir" PATH=/usr/bin:/bin "$tmpdir/extracted/agents-retro" --version)
if [[ "$binary_version" != "$expected" ]]; then
  printf 'Release version mismatch: tag=%s, --version=%s\n' "$tag" "$binary_version" >&2
  exit 1
fi

mv "$tmpdir/package.tar.gz" "$asset"
(
  cd -- "$(dirname -- "$asset")"
  filename=$(basename -- "$asset")
  shasum -a 256 "$filename" > "$filename.sha256"
)

#!/bin/bash
# Builds bin/cursor-tracker from src/cursor_tracker.c.
#
# The protocol glue is generated from the wayland-protocols package, so
# that and wayland's own development files are needed here, but only here:
# the binary is committed and needs nothing beyond libwayland-client.

set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
protocols="$(pkg-config --variable=pkgdatadir wayland-protocols)/staging"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

# ext-image-capture-source refers to the toplevel handle of
# ext-foreign-toplevel-list, so that one is generated too.
sources=()
for protocol in ext-image-copy-capture ext-image-capture-source ext-foreign-toplevel-list; do
  xml="$protocols/$protocol/$protocol-v1.xml"
  wayland-scanner client-header "$xml" "$build/$protocol-v1.h"
  wayland-scanner private-code "$xml" "$build/$protocol-v1.c"
  sources+=("$build/$protocol-v1.c")
done

# shellcheck disable=SC2046
gcc -O2 -Wall -Wextra -I"$build" -o "$repo/bin/cursor-tracker" \
  "$repo/src/cursor_tracker.c" "${sources[@]}" \
  $(pkg-config --cflags --libs wayland-client)

echo "built $repo/bin/cursor-tracker"

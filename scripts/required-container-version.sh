#!/bin/bash
# Print the apple/container version the patched socktainer pins, without
# touching vendor/socktainer. A patch can move the pin, so this applies
# patches/ to a scratch copy of the submodule's Package.swift: reading the
# working tree would need `make patch` first, which resets the submodule and
# would throw away hand edits made there.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

git -C "$ROOT/vendor/socktainer" show HEAD:Package.swift > "$SCRATCH/Package.swift"
for patch in "$ROOT"/patches/*.patch; do
    # Outside a repository, git apply patches files relative to the current
    # directory; --include skips the patch's other files.
    (cd "$SCRATCH" && git apply --include=Package.swift "$patch")
done

VERSION="$(sed -n 's|.*apple/container\.git", exact: "\([0-9.]*\)".*|\1|p' "$SCRATCH/Package.swift" | head -1)"
[[ -n "$VERSION" ]] || { echo "could not read the apple/container version from vendor/socktainer/Package.swift" >&2; exit 1; }
echo "$VERSION"

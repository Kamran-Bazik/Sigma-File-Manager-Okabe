#!/bin/bash
# Gets upstream at the audited commit into ./src, applies the patch, installs the pinned Rust.
set -euo pipefail
git init -q src
git -C src config core.autocrlf false
git -C src fetch -q --depth 1 "$UPSTREAM" "$SHA"
git -C src checkout -q FETCH_HEAD
test "$(git -C src rev-parse HEAD)" = "$SHA"
git -C src apply --check ../okabe/okabe.patch
git -C src apply ../okabe/okabe.patch
git -C src diff --stat
rustup toolchain install "$RUST" --profile minimal
rustup default "$RUST"
rustc -vV

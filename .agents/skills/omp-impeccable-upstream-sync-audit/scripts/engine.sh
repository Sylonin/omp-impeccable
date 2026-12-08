#!/bin/sh
# Builds or tests ~/src/impeccable-fork on build-host with its ~/impeccable-fork/build.sh (static musl, as upstream's
# release-engine.yml). No arguments: release build, copied back to /tmp/impeccable-engine-<ENGINE_VERSION>/impeccable
# (the oracle's normalizer expects a binary named impeccable). Arguments: cargo arguments, e.g.
# `engine.sh test -p impeccable-comp-verbs`.
# Env: IMPECCABLE_FORK (default ~/src/impeccable-fork), IMPECCABLE_BUILD_HOST (default user@build-host).
set -eu
fork=${IMPECCABLE_FORK:-$HOME/src/impeccable-fork}
host=${IMPECCABLE_BUILD_HOST:-user@build-host}

# Compared by content and written without the source mtimes, so a changed file is newer than the last build and
# cargo rebuilds exactly what changed. --delete drops files upstream removed: cargo still builds a stale tests/*.rs.
rsync -rlpD --checksum --delete \
  --exclude=.git --exclude=node_modules --exclude=target --exclude=dist --exclude=dist-local \
  --exclude=/build.sh --exclude='/*.log' \
  "$fork/" "$host:impeccable-fork/"

# The capture tests' font checks need fontconfig to map Arial onto Liberation Sans.
ssh "$host" "cd ~/impeccable-fork && FONTCONFIG_FILE=\$HOME/.cache/impeccable-test-fonts.conf ./build.sh $*"

if [ $# -eq 0 ]; then
  out=/tmp/impeccable-engine-$(cat "$fork/ENGINE_VERSION")/impeccable
  mkdir -p "$(dirname "$out")"
  scp -q "$host:impeccable-fork/target/x86_64-unknown-linux-musl/release/impeccable" "$out"
  IMPECCABLE_LAUNCHER_PROBE=1 "$out" engine-probe
  echo "$out"
fi

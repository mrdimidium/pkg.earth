#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
# SPDX-License-Identifier: BSD-3-Clause

# Builds pkg-earth, starts it in a temporary directory, runs smoke tests, cleans up.
#
# Usage:
#   ./tests/smoke/run-local.sh          # build both release binaries, default port 2025
#   ./tests/smoke/run-local.sh --no-build # use the binaries already built by CI
#   PKG_EARTH_PORT=9999 ./tests/smoke/run-local.sh

set -euo pipefail
cd "$(dirname "$0")/../.."

case "${1:-}" in
    "")
        echo "Building release binaries..."
        cargo build --release --locked --workspace
        ;;
    --no-build) ;;
    *) echo "Usage: $0 [--no-build]" >&2; exit 2 ;;
esac

TARGET_DIR="${CARGO_TARGET_DIR:-target}"
SERVER="$TARGET_DIR/release/pkg-earth"
SMOKE="$TARGET_DIR/release/smoke"
for binary in "$SERVER" "$SMOKE"; do
    if [[ ! -x "$binary" ]]; then
        echo "Missing executable: $binary. Run cargo build --release --locked --workspace first." >&2
        exit 1
    fi
done

PORT="${PKG_EARTH_PORT:-2025}"
BASE_URL="http://127.0.0.1:${PORT}"

TMPDIR="$(mktemp -d)"
LOGFILE="$TMPDIR/pkg-earth.log"
cleanup() {
    if [[ -n "${PID:-}" ]]; then
        kill "$PID" 2>/dev/null || true
        wait "$PID" 2>/dev/null || true
    fi
    rm -rf "$TMPDIR"
}
trap cleanup EXIT

# Write minimal config
cat > "$TMPDIR/pkg-earth.toml" <<EOF
appname = "smoke"
dirname = "$TMPDIR/state"

[[listen]]
addr = "127.0.0.1:${PORT}"
hostnames = []

[server]
shutdown_timeout = 5
request_timeout = 600
max_body_size = "64 MB"
max_concurrent_requests = 64
rate_limit_period = 1
rate_limit_burst_size = 200

[logging]
enabled = true
log_level = "info"
log_format = "json"
EOF

mkdir -p "$TMPDIR/state"

# Start pkg-earth
echo "Starting pkg-earth on ${BASE_URL}..."
echo "Server log: ${LOGFILE}"
"$SERVER" --config="$TMPDIR/pkg-earth.toml" >"$LOGFILE" 2>&1 &
PID=$!

# Both indexes must finish; the Go refresh alone does not mean Zig is ready.
indexes_ready() {
    grep -q '"message":"index refreshed".*"backend":"go"' "$LOGFILE" &&
        grep -q '"message":"index refreshed".*"backend":"zig"' "$LOGFILE"
}
echo "Waiting for both indexes to load..."
for i in $(seq 1 120); do
    if indexes_ready; then
        echo "Index loaded after ${i}s"
        break
    fi
    if ! kill -0 "$PID" 2>/dev/null; then
        echo "pkg-earth exited unexpectedly. Server log:"
        cat "$LOGFILE"
        exit 1
    fi
    sleep 1
done

if ! indexes_ready; then
    echo "Timed out waiting for index. Server log:"
    cat "$LOGFILE"
    exit 1
fi

# Run smoke tests
PKG_EARTH_URL="${BASE_URL}" "$SMOKE"

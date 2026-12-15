#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL to capture.}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to an output directory outside the project source.}"
RUNTIME_DIR="${RUNTIME_DIR:-/home/runner/work/_temp/omgithub-runtime}"
CAPTURE_SCRIPT="$RUNTIME_DIR/scripts/default-capture.mjs"

run() { /usr/bin/time -p "$@"; }

[[ "$CAPTURE_URL" =~ ^https?:// ]] || { echo "CAPTURE_URL must be an absolute HTTP(S) URL." >&2; exit 1; }
[[ -f "$CAPTURE_SCRIPT" ]] || { echo "Capture runtime not found: $CAPTURE_SCRIPT" >&2; exit 1; }
run mkdir -p "$CAPTURE_DIR"
export CAPTURE_URL CAPTURE_DIR
CAPTURE_STRICT="${CAPTURE_STRICT:-1}"
export CAPTURE_STRICT
# The runtime opens this exact URL, waits for rendered content, captures desktop/mobile,
# and closes the browser it launched. Its exit codes distinguish transient failures (75).
run node "$CAPTURE_SCRIPT"
for view in desktop mobile; do
  image="$CAPTURE_DIR/final-$view.png"
  [[ -s "$image" ]] || { echo "Capture did not produce a non-empty image: $image" >&2; exit 1; }
done

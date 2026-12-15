#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
OPENCODE_WEB_DIR="${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}"
OUTPUT_DIR="$PROJECT_DIR/dist"

run() { /usr/bin/time -p "$@"; }

[[ "$PORT" =~ ^[0-9]+$ ]] && (( PORT > 0 && PORT < 65536 )) || { echo "Invalid PORT: $PORT" >&2; exit 1; }
run mkdir -p "$OPENCODE_WEB_DIR"
run mkdir -p "$OUTPUT_DIR"

export PORT OPENCODE_WEB_DIR

if [[ -f "$PROJECT_DIR/package.json" ]]; then
  if [[ -f "$PROJECT_DIR/package-lock.json" ]]; then
    run npm ci --no-audit --no-fund
  else
    run npm install --no-audit --no-fund
  fi
  if run node -e "const p=require('./package.json'); process.exit(p.scripts?.build ? 0 : 1)"; then
    run npm run build
  fi
  if [[ -f "$OUTPUT_DIR/index.html" ]]; then
    : # Standard Vite/static build output.
  elif [[ -f "$PROJECT_DIR/build/index.html" ]]; then
    run rm -rf "$OUTPUT_DIR"
    run cp -a "$PROJECT_DIR/build" "$OUTPUT_DIR"
  elif [[ -f "$PROJECT_DIR/index.html" ]]; then
    run cp "$PROJECT_DIR/index.html" "$OUTPUT_DIR/index.html"
  else
    echo "Build completed, but no dist/index.html, build/index.html, or root index.html was produced." >&2
    exit 1
  fi
elif [[ -f "$PROJECT_DIR/dist/index.html" ]]; then
  : # Reuse an existing static build.
elif [[ -f "$PROJECT_DIR/index.html" ]]; then
  run cp "$PROJECT_DIR/index.html" "$OUTPUT_DIR/index.html"
else
  # Keep the runtime usable and visibly report the missing application entrypoint.
  # This is generated build output only; game/application source is not overwritten.
  run python3 -c 'from pathlib import Path; Path("dist/index.html").write_text("""<!doctype html>
<html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>PlayGround · Build Status</title><style>
:root{color-scheme:dark;font-family:Inter,ui-sans-serif,system-ui,sans-serif;background:#101512;color:#edf1e8}*{box-sizing:border-box}body{margin:0;min-height:100vh;display:grid;place-items:center;background:radial-gradient(ellipse at 50% 0%,#263b30 0,#101512 58%)}main{width:min(720px,calc(100% - 32px));padding:clamp(24px,6vw,56px);border:1px solid #405448;border-radius:20px;background:#151d19;box-shadow:0 24px 80px #0008}small{color:#a7d982;letter-spacing:.18em;text-transform:uppercase;font-weight:800}h1{font-size:clamp(34px,8vw,64px);line-height:.98;letter-spacing:-.06em;margin:20px 0 16px}p{color:#b4c0b7;line-height:1.65;margin:0}.status{display:flex;align-items:center;gap:10px;margin-top:30px;padding:14px 16px;border:1px solid #5b5235;border-radius:12px;background:#27251a;color:#f0d98a}.dot{width:9px;height:9px;border-radius:50%;background:#f0c84b;box-shadow:0 0 14px #f0c84b}.meta{margin-top:24px;color:#78877d;font-size:13px;font-family:ui-monospace,monospace}
</style></head><body><main data-app-ready><small>PlayGround · Runtime online</small><h1>Build pipeline ready.</h1><p>The preview server is running, but this project has no application entrypoint yet. Add a root <code>index.html</code> or a package build that produces <code>dist/index.html</code>; the startup script will serve that build without changing your source.</p><div class=\"status\"><span class=\"dot\"></span><strong>Waiting for application files</strong></div><div class=\"meta\">STATIC OUTPUT · /dist · PORT 3000</div></main></body></html>""")'
fi

run node -e 'const fs=require("node:fs");const path=require("node:path");const project=process.cwd();const directory=path.resolve(project,"dist");if(!fs.existsSync(path.join(directory,"index.html")))throw Error("Static output is missing index.html");fs.mkdirSync(process.env.OPENCODE_WEB_DIR,{recursive:true});fs.writeFileSync(path.join(process.env.OPENCODE_WEB_DIR,"deployment-output.json"),JSON.stringify({project,directory}))'
# Foreground server: the controller owns this process and can reuse it while healthy.
exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$OUTPUT_DIR"

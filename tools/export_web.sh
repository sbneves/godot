#!/usr/bin/env bash
# Exports the platformer to Web (HTML5) with headless Godot and prepares it
# for hosting where files must stay under 32 MiB: the .wasm is gzipped and a
# small fetch shim in index.html decompresses it in the browser.
# Usage: tools/export_web.sh [path-to-godot-binary]
# With CRASH_LOG=1 (previews only) the page also records what happened before a
# crash and shows it with a copy button: see tools/crash_log.js.
# With TELEMETRY=1 (the itch.io build only) the game may ask the player to send play
# data: see autoload/telemetry.gd.
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/brackleys-beginner-tutorial"
OUT="$ROOT/build/web"

rm -rf "$OUT" && mkdir -p "$OUT"
"$GODOT" --headless --path "$PROJECT" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$PROJECT" --export-release "Web" "$OUT/index.html"

# The host only serves known file types, so ship the engine (.wasm, gzipped)
# and the game data (.pck) as base64 text; the shim below decodes them.
gzip -9 -c "$OUT/index.wasm" | base64 -w0 > "$OUT/index.wasm.txt"
base64 -w0 "$OUT/index.pck" > "$OUT/index.pck.txt"
rm "$OUT/index.wasm" "$OUT/index.pck"

python3 - "$OUT/index.html" <<'PY'
import sys
p = sys.argv[1]
html = open(p, encoding="utf-8").read()
shim = """<meta name="claude:search" content="Knight's Quest is a small 2D pixel-art platformer made with Godot. Run and jump a little knight across grassy blocks, collect coins and avoid enemies, using on-screen touch buttons or the keyboard.">
<script>
// The engine asks for index.wasm and index.pck; serve the base64 .txt copies
// (the .wasm one is also gzipped) and decode them here.
(() => {
  const realFetch = window.fetch.bind(window);
  const fromB64 = (s) => {
    if (Uint8Array.fromBase64) return Uint8Array.fromBase64(s);
    const bin = atob(s), out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  };
  window.fetch = async (input, init) => {
    const url = typeof input === 'string' ? input : input.url;
    const m = /index\\.(wasm|pck)(\\?|$)/.exec(url);
    if (!m) return realFetch(input, init);
    const res = await realFetch(url.replace('index.' + m[1], 'index.' + m[1] + '.txt'), init);
    let buf = fromB64((await res.text()).trim());
    if (buf[0] === 0x1f && buf[1] === 0x8b) {
      const stream = new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'));
      buf = new Uint8Array(await new Response(stream).arrayBuffer());
    }
    const type = m[1] === 'wasm' ? 'application/wasm' : 'application/octet-stream';
    return new Response(buf, { status: 200, headers: { 'Content-Type': type, 'Content-Length': String(buf.length) } });
  };
})();
</script>
"""
import re
# Put the shim right after <title>, whatever the project name is, and stop the
# build if it is missing: without it the page can't load the .txt files.
html, n = re.subn(r"<title>.*?</title>", lambda m: m.group(0) + "\n" + shim, html, count=1)
if n != 1:
    sys.exit("export_web.sh: <title> not found in index.html, fetch shim not injected")
open(p, "w", encoding="utf-8").write(html)
PY
# Godot copies a sound's whole buffer several times on every play (and the
# music's, ~14 MB, on every loop), which can stall the game. The buffers are
# never written to, so let all the players share the original.
python3 - "$OUT/index.js" <<'PY'
import sys
p = sys.argv[1]
js = open(p, encoding="utf-8").read()
old = "getAudioBuffer(){return this._duplicateAudioBuffer()}"
if js.count(old) != 1:
    sys.exit("export_web.sh: getAudioBuffer not found in index.js, audio patch not applied")
open(p, "w", encoding="utf-8").write(js.replace(old, "getAudioBuffer(){return this._audioBuffer}"))
PY
if [ "${CRASH_LOG:-0}" = 1 ]; then
python3 - "$OUT/index.html" "$ROOT/tools/crash_log.js" <<'PY'
import sys
html = open(sys.argv[1], encoding="utf-8").read()
script = "</title>\n<script>\n" + open(sys.argv[2], encoding="utf-8").read() + "</script>"
open(sys.argv[1], "w", encoding="utf-8").write(html.replace("</title>", script, 1))
PY
fi
if [ "${TELEMETRY:-0}" = 1 ]; then
BUILD="$(git -C "$ROOT" rev-parse --short HEAD)" python3 - "$OUT/index.html" <<'PY'
import os, sys
html = open(sys.argv[1], encoding="utf-8").read()
script = "</title>\n<script>window.telemetryBuild = '%s';</script>" % os.environ["BUILD"]
open(sys.argv[1], "w", encoding="utf-8").write(html.replace("</title>", script, 1))
PY
fi
echo "Web build ready in $OUT"

#!/usr/bin/env python3
"""Bundle web/ into dist/: index.html with the worklet and engine embedded as
fallbacks, plus the worklet and wasm as separate files (the preferred route)."""
import base64, pathlib, shutil
root = pathlib.Path(__file__).resolve().parent.parent
web, dist = root / "web", root / "dist"
dist.mkdir(exist_ok=True)
html = (web / "index.html").read_text()
worklet = (web / "worklet.js").read_text()
wasm = (web / "engine.wasm").read_bytes()
assert "</script" not in worklet
html = html.replace("/*WORKLET*/", worklet, 1).replace("/*WASM*/", base64.b64encode(wasm).decode(), 1)
(dist / "index.html").write_text(html)
shutil.copy(web / "worklet.js", dist / "worklet.js")
shutil.copy(web / "engine.wasm", dist / "engine.wasm")
print(f"dist/index.html {len(html)//1024} KB, engine.wasm {len(wasm)} bytes")

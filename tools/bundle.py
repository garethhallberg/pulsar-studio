#!/usr/bin/env python3
"""Copy the web apps into dist/, ready to serve or publish.

dist/studio/       the rack (index.html, modules, worklet.js, engine.wasm)
dist/engine-test/  the original engine spike page, with its wasm and worklet
                   embedded as fallbacks
"""
import base64, pathlib, shutil

root = pathlib.Path(__file__).resolve().parent.parent
web, dist = root / "web", root / "dist"
if dist.exists():
    shutil.rmtree(dist)

shutil.copytree(web / "studio", dist / "studio")

spike = web / "engine-test"
out = dist / "engine-test"
out.mkdir(parents=True)
html = (spike / "index.html").read_text()
worklet = (spike / "worklet.js").read_text()
wasm = (spike / "engine.wasm").read_bytes()
html = html.replace("/*WORKLET*/", worklet, 1).replace("/*WASM*/", base64.b64encode(wasm).decode(), 1)
(out / "index.html").write_text(html)
shutil.copy(spike / "worklet.js", out / "worklet.js")
shutil.copy(spike / "engine.wasm", out / "engine.wasm")

for p in sorted(dist.rglob("*")):
    if p.is_file():
        print(f"{p.relative_to(dist)}  {p.stat().st_size:,} bytes")

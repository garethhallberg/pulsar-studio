"""Build docs/tutorials.html from the guide. Requires Python-Markdown."""
from html import escape
from pathlib import Path
import re

import markdown

docs = Path(__file__).resolve().parents[1] / "docs"
source = (docs / "tutorials.md").read_text(encoding="utf-8")
chapters = re.split(r"^## ", source, flags=re.M)[1:]
links, sections = [], []
for i, chapter in enumerate(chapters):
    title, body = chapter.split("\n", 1)
    anchor = re.sub("[^a-z0-9]+", "-", title.lower()).strip("-")
    label = escape(re.sub(r"^Tutorial \d+: ", "", title))
    number = f"{i:02}" if i else "•"
    links.append(f'<a href="#{anchor}"><b>{number}</b>{label}</a>')
    content = markdown.markdown(body, extensions=["tables", "sane_lists"])
    content = content.replace("<table>", '<div class="scroll" tabindex="0"><table>').replace("</table>", "</table></div>")
    sections.append(f'<section id="{anchor}"><h2><small>{number}</small>{label}</h2>\n{content}</section>')

page = """<!doctype html>
<html lang="en-GB">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Pulsar Studio · Tutorials</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#141619;color:#e6e5df;font:17px/1.65 system-ui,sans-serif}
.layout{max-width:1250px;margin:auto;display:grid;grid-template-columns:310px minmax(0,1fr)}
aside{position:sticky;top:0;height:100vh;overflow:auto;background:#1c2025;border-inline:1px solid #32383c;padding:22px 12px}
.brand{display:flex;gap:12px;align-items:center;padding:6px 12px 18px;font-weight:750;font-size:20px;color:white;text-decoration:none}
svg{width:46px;color:#78e3cd}
nav a{display:flex;gap:11px;align-items:baseline;padding:9px 10px;border-radius:5px;color:#c3cbd2;text-decoration:none;font-size:14px;line-height:1.4}
nav b,small{color:#79e3cd;font:600 13px ui-monospace,monospace}
nav b{min-width:19px}
nav a:hover,nav a[aria-current]{background:#303b40;color:white}
main{padding:48px clamp(20px,5vw,72px) 35vh;min-width:0}
h1,h2,h3{line-height:1.18;letter-spacing:-.03em;text-wrap:balance;color:#fff}
h1{font-size:clamp(36px,5vw,56px);margin:0 0 10px}
h2{display:flex;gap:16px;align-items:baseline;font-size:clamp(28px,3vw,38px);margin:0 0 24px}
small{font-size:20px}
h3{font-size:24px;margin:40px 0 14px}
strong{color:#ffcf82}
a{color:#79e3cd;text-underline-offset:4px}
section{border-top:1px solid #41464d;margin-top:44px;padding-top:32px;scroll-margin-top:16px}
li{padding-left:5px;margin:9px 0}
li::marker{color:#79e3cd;font-weight:bold}
ol,ul{padding-left:1.5em}
.scroll{overflow:auto;margin:24px 0}
table{border-collapse:collapse;width:100%;font-size:15px;font-variant-numeric:tabular-nums}
th,td{text-align:left;vertical-align:top;padding:9px 12px;border-bottom:1px solid #41464d}
th{background:#273336;color:#9ff3dd}
tr:nth-child(even){background:#1c2025}
.top{display:none}
@media(max-width:840px){
.layout{display:flex;flex-direction:column}
aside{position:static;height:auto;width:100%}
main{padding-top:26px}
nav{columns:2 235px}
nav a{break-inside:avoid}
.top{display:block;position:fixed;bottom:10px;right:12px;padding:7px 13px;background:#273336;border-radius:5px;font-size:14px}
}
@media print{
aside,.top{display:none}
.layout{display:block}
main{padding:0}
body{font-size:11pt}
*{color:black!important;background:white!important}
section{break-before:page;margin:0}
h2,h3,tr{break-inside:avoid}
.scroll{overflow:visible}
}
</style>
<div class="layout">
<aside id="contents">
<a class="brand" href="#guide"><svg viewBox="0 0 48 34" aria-hidden="true"><path d="M0 18H10L15 7L22 29L28 3L34 18H48" fill="none" stroke="currentColor" stroke-width="3"/></svg>Pulsar Studio</a>
<nav aria-label="Tutorials">NAVIGATION</nav>
</aside>
<main id="guide">
<h1>Studio tutorials</h1>
<p>LESSON_COUNT hands-on lessons. For the modular case, jump to <a href="#tutorial-16-your-first-patch">Your first patch</a>, <a href="#tutorial-17-conducting-a-sequence">Conductor-8</a>, <a href="#tutorial-18-read-the-oscilloscope">the oscilloscope</a>, <a href="#tutorial-19-a-whole-track-boxes-and-case-together">a whole track</a> or <a href="#tutorial-20-catch-a-voltage">making melodies from noise</a>. For four more whole tracks with playable songs, start with <a href="#tutorial-28-one-more-turn-how-a-groove-evolves">One More Turn</a>.</p>
CHAPTERS
</main>
</div>
<a class="top" href="#contents">↑ Contents</a>
<script>
const sections = [...document.querySelectorAll('section')];
const links = document.querySelectorAll('nav a');
let active = -1;
function markChapter() {
  const i = sections.findLastIndex(section => section.getBoundingClientRect().top <= 100);
  if (i === active) return;
  links[active]?.removeAttribute('aria-current');
  active = i;
  if (i < 0) return;
  links[i].setAttribute('aria-current','location');
  const side = document.querySelector('aside');
  if (getComputedStyle(side).position === 'sticky') {
    const rect = links[i].getBoundingClientRect();
    if (rect.bottom > innerHeight || rect.top < 0) side.scrollTop += rect.top - innerHeight / 2;
  }
}
addEventListener('scroll',markChapter,{passive:true});
markChapter();
</script>
</html>
"""
(docs / "tutorials.html").write_text(page.replace("LESSON_COUNT", str(len(chapters) - 1)).replace("NAVIGATION", "\n".join(links)).replace("CHAPTERS", "\n".join(sections)), encoding="utf-8")

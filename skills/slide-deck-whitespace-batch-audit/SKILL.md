---
name: slide-deck-whitespace-batch-audit
description: |
  This skill should be used when auditing a multi-slide HTML deck (rendered in a web viewer with thumbnail navigation) for whitespace/density anti-patterns across every slide in one pass. It drives the viewer via browser automation, clicks through each thumbnail, and runs a DOM-rasterization audit on the active slide iframe — emitting a side-by-side table of white ratio, cover ratio, and content-box count per slide so under-filled or over-empty slides can be ranked at a glance. Trigger phrases: audit whole deck, batch slide audit, deck whitespace report, scan all slides, slide density table, find empty slides in deck, deck-level layout audit, whiteRatio across deck, rank slides by whitespace, full-deck design review.
license: AGPL-3.0
---

## Overview

This skill turns a multi-slide HTML deck (served by any viewer that exposes a thumbnail strip and an iframe-hosted active slide) into a quantitative whitespace report. For each slide it computes three numbers: `white` (fraction of viewport not covered by content), `cover` (its complement), and `boxes` (count of visible content elements). The output is a single ranked table that surfaces which slides are too empty (high white ratio) or suspiciously sparse (low box count) without opening each slide by hand.

The audit logic is DOM rasterization: every visible element that is either media (IMG / SVG / VIDEO / CANVAS / PICTURE) or carries a non-empty text node is projected onto a coarse 100×56 grid. Cells touched by any content box flip to 1; the uncovered ratio across the grid is the white ratio. This is intentionally cheaper than pixel-accurate rendering and produces a stable, comparable score across slides of the same viewport size.

## Inputs

- `viewer_url`: the URL of the deck viewer page (must host the active slide inside an iframe with id `main-frame` — or supply a custom selector).
- `slide_count`: how many slides to iterate. If unknown, query `document.querySelectorAll('.thumb-item').length` first.
- `thumb_selector` (default `.thumb-item`): selector for thumbnail click targets in the host page.
- `slide_id_selector` (default `.thumb-item.active .thumb-num`): selector that yields a stable id for the currently active slide (used for the table's `slide_id` column).
- `iframe_id` (default `main-frame`): id of the iframe whose content is audited.
- `grid` (default 100×56): rasterization grid size; keep aspect ratio close to viewport to avoid skew.

## Steps

1. Open the deck viewer URL in a controlled browser (any automation that can navigate and run JS in the host page — Playwright, Puppeteer, Selenium, or a CDP wrapper). Wait until the thumbnail strip is populated.
2. Confirm `slide_count` by querying the thumb selector length. If the input mismatches the DOM, prefer the DOM value and log a warning.
3. For each index `i` in `[0, slide_count)`:
   a. Execute `document.querySelectorAll(THUMB_SELECTOR)[i].click()` in the host page to switch slides.
   b. Sleep ~1.5s (or poll for an `active` class transition) so animations and lazy content settle.
   c. Read the active slide id via `slide_id_selector` (textContent of the matched node).
   d. Run the audit JS (see Audit JS Template below) inside the host page — it reaches into the iframe by id and rasterizes its body.
   e. Parse the returned JSON `{white, cover, boxes}` and append a row.
4. Print a fixed-width table with columns `idx | slide_id | white | cover | boxes`. Sort by `white desc` for a follow-up "densify these slides" list if helpful.
5. Flag slides where `white > 0.45` (too empty) or `boxes < 4` (suspiciously sparse) as candidates for redesign.

## Audit JS Template

This is the in-page script. It assumes the active slide is inside an iframe — adapt the first three lines if the slide is in the same document.

```javascript
var ifr = document.getElementById(IFRAME_ID);
var w = ifr.contentWindow, d = ifr.contentDocument;
var vw = w.innerWidth || ifr.clientWidth, vh = w.innerHeight || ifr.clientHeight;
// Skip animations so we audit the final layout, not a transient frame
if (w.gsap && w.gsap.globalTimeline.totalDuration() > 0) {
  w.gsap.globalTimeline.totalTime(w.gsap.globalTimeline.totalDuration());
}
function isContent(el) {
  if (["IMG","SVG","VIDEO","CANVAS","PICTURE"].indexOf(el.tagName) >= 0) return true;
  for (var i = 0; i < el.childNodes.length; i++) {
    var n = el.childNodes[i];
    if (n.nodeType === 3 && n.textContent.trim()) return true;
  }
  return false;
}
var GW = 100, GH = 56, cellW = vw/GW, cellH = vh/GH;
var grid = new Uint8Array(GW * GH), boxes = 0;
var els = d.body.getElementsByTagName("*");
for (var i = 0; i < els.length; i++) {
  var el = els[i], cs = w.getComputedStyle(el);
  if (cs.opacity === "0" || cs.visibility === "hidden" || cs.display === "none") continue;
  if (!isContent(el)) continue;
  var r = el.getBoundingClientRect();
  if (r.width < 4 || r.height < 4) continue;
  if (r.right < 0 || r.bottom < 0 || r.left > vw || r.top > vh) continue;
  boxes++;
  var x1 = Math.max(0, Math.floor(r.left/cellW)), y1 = Math.max(0, Math.floor(r.top/cellH));
  var x2 = Math.min(GW-1, Math.floor(r.right/cellW)), y2 = Math.min(GH-1, Math.floor(r.bottom/cellH));
  for (var y = y1; y <= y2; y++) for (var x = x1; x <= x2; x++) grid[y*GW + x] = 1;
}
var c = 0; for (var k = 0; k < grid.length; k++) c += grid[k];
JSON.stringify({
  white: Math.round((1 - c/(GW*GH)) * 1000) / 1000,
  cover: Math.round((c/(GW*GH)) * 1000) / 1000,
  boxes: boxes
});
```

## Output Format

```
idx | slide_id | white | cover | boxes
----+----------+-------+-------+------
  1 | 01       | 0.412 | 0.588 | 12
  2 | 02       | 0.287 | 0.713 | 18
  ...
```

## Notes & Gotchas

- The grid is intentionally coarse. Do not chase pixel-perfect coverage — relative ranking matters, not absolute fidelity.
- `isContent` is a heuristic. Pure decorative wrappers (e.g. background-only divs) are excluded by design, which is what makes the white ratio meaningful as a content-density metric.
- Settle time (1.5s default) must cover viewer transition + GSAP timeline + lazy image load. Increase to 2.5–3s for image-heavy decks.
- If the viewer renders slides directly (no iframe), drop the iframe indirection and read `document` instead.
- Animation skip uses GSAP if present; for other libraries, add an equivalent jump-to-end or wait for animation-end events.



---

## About

Generated by **frago** — An Agent OS that turns ad-hoc agent runs into reusable recipes.

Install: `uv tool install frago-cli`
Homepage: https://frago.ai · Docs: https://docs.frago.ai

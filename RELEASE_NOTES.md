## What's in this release

First public release of slide-whitespace-audit. Catches the common LLM/sub-agent failure where generated slide HTML has its content collapsed to the top of the viewport leaving a large empty area below, a problem the generating agent cannot self-detect because it reasons about content hierarchy rather than viewport pixel occupancy.

## Features

- Grid-rasterization algorithm (100x56 cells over a 1280x720 viewport) that marks every cell whose center falls inside a content element's bounding rect, then reports `whiteRatio = 1 - cover`.
- Content-element classification: text-bearing leaves, `<img>`, `<svg>`, `<video>`, `<canvas>`, and elements with computed `background-image`.
- Visibility filter that drops `opacity:0`, `visibility:hidden`, `display:none`, off-viewport rects, and pointer-events-none decorations.
- Four-band threshold table (healthy / borderline / over-sparse / deliberately-sparse-or-broken) with repair recommendations per band.
- Repair pattern playbook: enlarge typography first, then add stat cells, impact rows, or footer callouts — in cost order.
- Anti-pattern guidance: never inflate fonts past readability, never "fix" deliberately sparse hero / quote / formula slides, never count purely decorative backgrounds as content.

## Known limitations

- Designed for fixed-viewport layouts only. Free-flowing pages (blog posts, docs) are out of scope.
- A full-viewport wrapper with a `background-image` will fool the algorithm into reporting `whiteRatio = 0.000`. The skill documents this and recommends an element exclusion list.
- Must wait for entry animations to complete before sampling (typically by forcing the GSAP global timeline to its end state) or transient mid-animation states will skew results.

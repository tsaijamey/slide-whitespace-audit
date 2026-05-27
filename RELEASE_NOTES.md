## What's in this release

Initial release of slide-deck-whitespace-batch-audit. Turns a multi-slide HTML deck served by a viewer with thumbnail navigation into a quantitative density report in one pass.

## Features

- DOM-rasterization audit JS that projects text nodes, images, SVGs, canvases, and videos onto a 100×56 grid and computes white ratio + cover ratio + visible content-box count
- Thumbnail-driven batch driver that iterates every slide in the deck via host-page clicks and reads the active slide id from the sidebar for stable row labels
- Automatic GSAP timeline skip so the audit measures the final layout, not a mid-animation frame
- Configurable iframe id, thumbnail selector, slide-id selector, and grid size for any viewer that follows the iframe-hosted-active-slide pattern
- Fixed-width markdown-friendly output table ready to paste into a review document

## Known limitations

- Assumes the active slide is hosted inside an iframe — for viewers that render slides in the host document, drop the iframe indirection and read `document` directly
- Settle time between slide switches is a fixed sleep; image-heavy or transition-heavy decks may need to bump from 1.5s to 2.5–3s
- Content detection is heuristic (media tags + non-empty text nodes); decorative wrappers are intentionally excluded so the white ratio reflects perceived content density rather than raw DOM occupancy
- Animation skip only handles GSAP timelines; other animation libraries need an equivalent jump-to-end injected

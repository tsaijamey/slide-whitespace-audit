## What's in this release

v0.1.2 adds a ready-to-run batch driver for the [frago `knowledge_slides`](https://github.com/tsaijamey/frago) deck viewer, so users of that workflow can scan a whole deck for whitespace anti-patterns with a single command. The audit algorithm and thresholds are unchanged from v0.1.0.

## Note on v0.1.1

v0.1.1 was published in error: an automated skill-publish pass re-derived the skill under a new name (`slide-deck-whitespace-batch-audit`) and deleted the original `slide-whitespace-audit` files. v0.1.2 reverts that change and adds the intended example runner. If you installed v0.1.1, uninstall it and reinstall v0.1.2 (`gh skill uninstall tsaijamey/slide-whitespace-audit` followed by `gh skill install tsaijamey/slide-whitespace-audit`).

## What's new in v0.1.2

- `skills/slide-whitespace-audit/examples/audit-deck-frago-knowledge-slides.sh` — batch driver for the frago `knowledge_slides` viewer. Iterates the thumbnail strip, switches each slide, runs the audit JS in the active `#main-frame` iframe, and prints `idx | slide_id | white | cover | boxes`.
- Required positional arg: `DATA_DIR` (the deck data directory).
- Optional env overrides: `FRAGO_BIN` (frago CLI path), `RECIPE_NAME` (default `knowledge_slides`), `GROUP` (chrome tab group, default `audit-deck`), `SETTLE_MS` (per-slide settle delay, default `1500`).
- Viewer DOM selectors (`.thumb-item`, `#main-frame`, `.thumb-item.active .thumb-num`) are intentionally hard-coded — they are the viewer's contract, not configurable inputs. A different viewer needs a separate example, not a flag.
- SKILL.md gains an `## Example runners` section indexing the `examples/` directory so future viewer adapters can be added the same way.
- No new runtime dependencies. The script runs on bash + the `frago` CLI + standard unix tools (awk/grep/sed/tr).

## Carryover from v0.1.0

The core algorithm (100x56 grid rasterization), four-band threshold table, repair-pattern playbook, and anti-pattern guidance are unchanged. See the v0.1.0 release notes for the full algorithm summary.

#!/usr/bin/env bash
# audit-deck-frago-knowledge-slides.sh
#
# Batch whitespace audit driver for the frago `knowledge_slides` workflow
# viewer. Launches the deck, iterates every thumbnail, runs the SKILL.md
# audit JS on the active iframe, and prints a sortable density table.
#
# Viewer assumptions — fixed contract, DO NOT parameterize:
#   - sidebar items selector   : .thumb-item
#   - active slide id selector : .thumb-item.active .thumb-num
#   - slide iframe id          : main-frame
# A different viewer needs a separate example, not a flag.
#
# Usage:
#   audit-deck-frago-knowledge-slides.sh <DATA_DIR>
#
# Optional env overrides:
#   FRAGO_BIN    Path to frago CLI                 (default: frago in PATH)
#   RECIPE_NAME  frago recipe to launch viewer     (default: knowledge_slides)
#   GROUP        chrome tab group                  (default: audit-deck)
#   SETTLE_MS    settle time between slide switches (default: 1500)

set -euo pipefail

DATA_DIR="${1:-}"
if [[ -z "$DATA_DIR" ]]; then
  echo "Usage: $0 <DATA_DIR>" >&2
  exit 2
fi
if [[ ! -d "$DATA_DIR" ]]; then
  echo "DATA_DIR does not exist or is not a directory: $DATA_DIR" >&2
  exit 2
fi

FRAGO="${FRAGO_BIN:-frago}"
RECIPE="${RECIPE_NAME:-knowledge_slides}"
GROUP="${GROUP:-audit-deck}"
SETTLE_MS="${SETTLE_MS:-1500}"

if ! command -v "$FRAGO" > /dev/null 2>&1; then
  echo "frago CLI not found: $FRAGO (override with FRAGO_BIN=/abs/path)" >&2
  exit 127
fi

# settle_sec = SETTLE_MS / 1000 (one-decimal precision, no python dep)
settle_sec=$(awk -v ms="$SETTLE_MS" 'BEGIN { printf "%.2f", ms/1000 }')

# --- 1. Launch viewer ---------------------------------------------------------
RUN_JSON=$("$FRAGO" recipe run "$RECIPE" --params "{\"data_dir\":\"$DATA_DIR\"}" 2>&1) || {
  echo "recipe run failed:" >&2; echo "$RUN_JSON" >&2; exit 3;
}
URL=$(printf '%s\n' "$RUN_JSON" | grep -oE 'http://127[^"]+' | head -1)
if [[ -z "$URL" ]]; then
  echo "Failed to extract viewer URL from recipe output:" >&2
  echo "$RUN_JSON" >&2
  exit 3
fi

# --- 2. Navigate --------------------------------------------------------------
"$FRAGO" chrome navigate "$URL" --group "$GROUP" > /dev/null 2>&1
sleep 4

# --- 3. Discover slide count from DOM (do not trust caller's count) -----------
COUNT_RAW=$("$FRAGO" chrome exec-js --group "$GROUP" \
  "document.querySelectorAll('.thumb-item').length" --return-value 2>&1)
COUNT=$(printf '%s\n' "$COUNT_RAW" | grep "Execution result:" \
  | sed 's/.*Execution result: //' | head -1 | tr -d '[:space:]')
if [[ -z "$COUNT" || ! "$COUNT" =~ ^[0-9]+$ || "$COUNT" -eq 0 ]]; then
  echo "Failed to read .thumb-item count from viewer. Got: '$COUNT'" >&2
  echo "Raw output:" >&2; echo "$COUNT_RAW" >&2
  exit 4
fi

# --- 4. Audit JS (mirrors SKILL.md "Steps" + "Audit JS Template") -------------
AUDIT_JS='
var ifr=document.getElementById("main-frame");
var w=ifr.contentWindow, d=ifr.contentDocument;
var vw=w.innerWidth||ifr.clientWidth, vh=w.innerHeight||ifr.clientHeight;
if(w.gsap&&w.gsap.globalTimeline.totalDuration()>0){w.gsap.globalTimeline.totalTime(w.gsap.globalTimeline.totalDuration());}
function isContent(el){
  if(["IMG","SVG","VIDEO","CANVAS","PICTURE"].indexOf(el.tagName)>=0) return true;
  for(var i=0;i<el.childNodes.length;i++){var n=el.childNodes[i];if(n.nodeType===3&&n.textContent.trim()) return true;}
  return false;
}
var GW=100,GH=56,cellW=vw/GW,cellH=vh/GH;
var grid=new Uint8Array(GW*GH);
var boxes=0;
var els=d.body.getElementsByTagName("*");
for(var i=0;i<els.length;i++){
  var el=els[i];var cs=w.getComputedStyle(el);
  if(cs.opacity==="0"||cs.visibility==="hidden"||cs.display==="none") continue;
  if(!isContent(el)) continue;
  var r=el.getBoundingClientRect();
  if(r.width<4||r.height<4) continue;
  if(r.right<0||r.bottom<0||r.left>vw||r.top>vh) continue;
  boxes++;
  var x1=Math.max(0,Math.floor(r.left/cellW)),y1=Math.max(0,Math.floor(r.top/cellH));
  var x2=Math.min(GW-1,Math.floor(r.right/cellW)),y2=Math.min(GH-1,Math.floor(r.bottom/cellH));
  for(var y=y1;y<=y2;y++) for(var x=x1;x<=x2;x++) grid[y*GW+x]=1;
}
var c=0;for(var k=0;k<grid.length;k++) c+=grid[k];
JSON.stringify({white:Math.round((1-c/(GW*GH))*1000)/1000,cover:Math.round((c/(GW*GH))*1000)/1000,boxes:boxes});
'

# Parse a numeric field out of a one-line JSON blob without python/jq.
# Matches "key":<digits-or-dot>, returns the value or empty.
parse_num() {
  local key="$1" json="$2"
  printf '%s\n' "$json" | grep -oE "\"$key\":[0-9.]+" | head -1 | cut -d: -f2
}

extract_exec_result() {
  # Pull the "Execution result: ..." line frago chrome prints.
  printf '%s\n' "$1" | grep "Execution result:" \
    | sed 's/.*Execution result: //' | head -1
}

# --- 5. Iterate and audit -----------------------------------------------------
echo "idx | slide_id | white | cover | boxes"
echo "----+----------+-------+-------+------"
for ((IDX=0; IDX<COUNT; IDX++)); do
  "$FRAGO" chrome exec-js --group "$GROUP" \
    "document.querySelectorAll('.thumb-item')[$IDX].click(); 'ok'" \
    > /dev/null 2>&1
  sleep "$settle_sec"

  AUDIT_RAW=$("$FRAGO" chrome exec-js --group "$GROUP" "$AUDIT_JS" --return-value 2>&1)
  RESULT=$(extract_exec_result "$AUDIT_RAW")

  SID_RAW=$("$FRAGO" chrome exec-js --group "$GROUP" \
    "(document.querySelectorAll('.thumb-item.active .thumb-num')[0]||{}).textContent || '?'" \
    --return-value 2>&1)
  SID=$(extract_exec_result "$SID_RAW" | tr -d '"' | tr -d '[:space:]')

  WHITE=$(parse_num white "$RESULT")
  COVER=$(parse_num cover "$RESULT")
  BOXES=$(parse_num boxes "$RESULT")

  printf " %2d | %-8s | %s | %s | %s\n" \
    "$((IDX+1))" "${SID:-?}" "${WHITE:-?}" "${COVER:-?}" "${BOXES:-?}"
done

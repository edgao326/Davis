#!/bin/bash
# Renders docs/manual/operation-manual.md to the PDF bundled in the app (Help ▸ Operation Manual).
# Needs Google Chrome for the HTML → PDF step. Run after editing the manual or its images.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=docs/manual/operation-manual.md
HTML=docs/manual/.operation-manual.html
OUT=Sources/DavisUI/Resources/Manual/Davis-Operation-Manual.pdf
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
mkdir -p "$(dirname "$OUT")"
python3 Scripts/manual_html.py "$SRC" "$HTML"
trap 'rm -f "$HTML"' EXIT
"$CHROME" --headless=new --disable-gpu --no-pdf-header-footer \
    --print-to-pdf="$PWD/$OUT" "file://$PWD/$HTML" 2>/dev/null
# Chrome marks what it writes as downloaded; a quarantined PDF in the app will not open.
xattr -c "$OUT"
echo "Wrote $OUT ($(du -h "$OUT" | cut -f1))"

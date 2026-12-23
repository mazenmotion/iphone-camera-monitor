#!/bin/bash
# Checks the geometry and draws both languages. Needs no permission and no iPhone.
set -euo pipefail; cd "$(dirname "$0")"
B="Shooting Monitor.app/Contents/MacOS/monitor"; O="${1:-$(mktemp -d)}"
"$B" --check
for l in en ar; do for s in permission connect ready lost failed bar tour0 tour1 tour2 tour3 tour4; do "$B" --window $l $s "$O/$l-$s.png"; "$B" --window $l $s "$O/$l-$s-dark.png" dark; done; done
echo "Pictures: $O"

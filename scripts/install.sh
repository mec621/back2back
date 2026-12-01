#!/bin/bash
# Builds Back2Back from this source code and puts it in /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh
pkill -x Back2Back 2>/dev/null || true
sleep 2
rm -rf /Applications/Back2Back.app
ditto build/Back2Back.app /Applications/Back2Back.app
open /Applications/Back2Back.app
echo "Installed. Look for Back2Back in your menu bar."

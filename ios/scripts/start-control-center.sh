#!/usr/bin/env zsh
set -euo pipefail
cd "$(dirname "$0")/.."
exec swift run TrenLinkBeaconSim "$@"

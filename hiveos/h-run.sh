#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
source ./h-manifest.conf
mkdir -p -- "$(dirname -- "$CUSTOM_LOG_BASENAME")"
exec ./xmrig --config="$CUSTOM_CONFIG_FILENAME" --log-file="$CUSTOM_LOG_BASENAME.log"

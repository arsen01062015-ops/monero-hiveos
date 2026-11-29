#!/usr/bin/env bash

monero_hiveos_config() (
    set -euo pipefail
    source "$(dirname -- "${BASH_SOURCE[0]}")/h-manifest.conf"

    : "${CUSTOM_URL:?Укажите адрес пула в Flight Sheet}"
    : "${CUSTOM_TEMPLATE:?Укажите кошелёк и шаблон воркера в Flight Sheet}"
    mkdir -p "$(dirname -- "$CUSTOM_CONFIG_FILENAME")"
    umask 077
    local config default_extras='{}'
    config=$(mktemp "${CUSTOM_CONFIG_FILENAME}.XXXXXX")
    trap 'rm -f -- "$config"' EXIT

    jq -n --arg urls "$CUSTOM_URL" --arg user "$CUSTOM_TEMPLATE" \
        --arg pass "${CUSTOM_PASS:-x}" --arg rig "${WORKER_NAME:-}" \
        --argjson extras "${CUSTOM_USER_CONFIG:-$default_extras}" --argjson port "$CUSTOM_API_PORT" '
        def allowed_options:
            type == "object" and (keys - ["cpu", "randomx", "tls", "tls-fingerprint"] | length == 0);
        if ($extras | allowed_options | not) then
            error("Extra config must be a JSON object with cpu, randomx, tls or tls-fingerprint")
        else
            {
                "autosave": false, "watch": false, "donate-level": 0, "donate-over-proxy": 0,
                "opencl": false, "cuda": false,
                "http": {"enabled": true, "host": "127.0.0.1", "port": $port, "restricted": true},
                "cpu": (($extras.cpu // {}) + {"enabled": true}),
                "randomx": ($extras.randomx // {}),
                "pools": [
                    ($urls | splits("\\s+") | select(length > 0)) as $url |
                    {"coin":"monero", "url": $url, "user": $user, "pass": $pass,
                     "rig-id": $rig, "tls": (if $extras | has("tls") then $extras.tls else $url | startswith("stratum+ssl://") end),
                     "tls-fingerprint": $extras["tls-fingerprint"]}
                ]
            } | if (.pools | length) == 0 then error("No pool endpoints") else . end
        end' > "$config"

    mv -f -- "$config" "$CUSTOM_CONFIG_FILENAME"
)

monero_hiveos_config

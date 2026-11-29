#!/usr/bin/env bash

monero_hiveos_stats() {
    local CUSTOM_NAME CUSTOM_VERSION CUSTOM_API_PORT CUSTOM_CONFIG_FILENAME CUSTOM_LOG_BASENAME
    local raw parsed temp
    source "$(dirname -- "${BASH_SOURCE[0]}")/h-manifest.conf"
    khs=0
    stats=null

    raw=$(curl -fsS --noproxy '*' --connect-timeout 1 --max-time "${API_TIMEOUT:-3}" \
        "http://127.0.0.1:$CUSTOM_API_PORT/1/summary" 2>/dev/null) || return 0
    temp=$(cpu-temp 2>/dev/null) || temp=
    parsed=$(jq -ce --arg temp "$temp" '
        select(.hashrate.total | type == "array") |
        [.hashrate.threads[]? | .[0] // 0] as $threads |
        ($temp | tonumber? // 0) as $temperature |
        (.results.shares_good // 0) as $accepted |
        {
            total: ((.hashrate.total[0] // 0) / 1000),
            data: {
                hs: $threads, hs_units: "hs",
                temp: ($threads | map($temperature)),
                fan: ($threads | map(0)),
                bus_numbers: ($threads | map(null)),
                uptime: (.uptime // 0),
                ver: .version, algo: (.algo // "rx/0"),
                ar: [$accepted, ([((.results.shares_total // 0) - $accepted), 0] | max)]
            }
        }' <<< "$raw" 2>/dev/null) || return 0
    khs=$(jq -r '.total' <<< "$parsed")
    stats=$(jq -c '.data' <<< "$parsed")
}

monero_hiveos_stats

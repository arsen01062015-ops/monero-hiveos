#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
repo=$PWD
cache=${SOURCE_CACHE:-"$repo/.cache/sources"}
output=${OUTPUT_DIR:-"$repo/dist"}
jobs=${BUILD_JOBS:-2}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo 'BUILD_JOBS must be a positive integer' >&2; exit 1; }
[[ $(uname -m) == x86_64 ]] || { echo 'An x86-64 build host is required' >&2; exit 1; }

mkdir -p -- "$cache" "$output"
cache=$(cd -- "$cache" && pwd)
output=$(cd -- "$output" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

download() {
    local name=$1 url=$2 checksum=$3
    if [[ ! -f $cache/$name ]]; then
        wget -q -O "$work/$name" "$url"
        echo "$checksum  $work/$name" | sha256sum -c -
        mv -- "$work/$name" "$cache/$name"
    fi
    echo "$checksum  $cache/$name" | sha256sum -c -
}

upstream=be97bc8f864fdd94b1c336c8ee62136578f0b080
download xmrig-v6.27.0.tar.gz "https://codeload.github.com/xmrig/xmrig/tar.gz/$upstream" \
    96ee633ce94fc4bb4e9303f350218b9b979b964afecf69dd01c9880914cd3370
download libuv-1.53.0.tar.gz https://dist.libuv.org/dist/v1.53.0/libuv-v1.53.0.tar.gz \
    cb0d6dd2128d5a95bd242c6cc982a24fe608fa93da57b6b4ec763b0018c53e64
download hwloc-2.15.0.tar.gz https://download.open-mpi.org/release/hwloc/v2.15/hwloc-2.15.0.tar.gz \
    f54bbdfc9f8015308c2e7bbab3e7789e47436a4a016689e5749a0c35d6877619
download openssl-3.5.9.tar.gz https://github.com/openssl/openssl/releases/download/openssl-3.5.9/openssl-3.5.9.tar.gz \
    603f5602e2eef00d77fbd429d34dcd5822bb301757a1bc9cdb24c670f1eb859a

mkdir -p "$work/xmrig"
tar -xzf "$cache/xmrig-v6.27.0.tar.gz" --strip-components=1 -C "$work/xmrig"
git -C "$work/xmrig" apply --check "$repo/zero-fee.patch"
git -C "$work/xmrig" apply "$repo/zero-fee.patch"

# Use the upstream dependency recipes with the checked archives.
cd "$work/xmrig/scripts"
printf '#!/bin/sh\necho %s\n' "$jobs" > "$work/nproc"
chmod +x "$work/nproc"
for spec in 'uv libuv-1.53.0.tar.gz' 'hwloc hwloc-2.15.0.tar.gz' 'openssl3 openssl-3.5.9.tar.gz'; do
    read -r recipe archive <<< "$spec"
    sed -E "s|^wget .* -O (.*)\$|cp \"\$SOURCE_ARCHIVE\" \1|" "build.$recipe.sh" > "$work/$recipe.sh"
    SOURCE_ARCHIVE="$cache/$archive" PATH="$work:$PATH" sh -e "$work/$recipe.sh"
done

deps="$work/xmrig/scripts/deps"
cmake -S "$work/xmrig" -B "$work/build" \
    -DCMAKE_BUILD_TYPE=Release -DXMRIG_DEPS="$deps" \
    -DOPENSSL_INCLUDE_DIR="$deps/include" \
    -DOPENSSL_SSL_LIBRARY="$deps/lib/libssl.a" -DOPENSSL_CRYPTO_LIBRARY="$deps/lib/libcrypto.a" \
    -DWITH_OPENCL=OFF -DWITH_CUDA=OFF
cmake --build "$work/build" --parallel "$jobs"

source "$repo/hiveos/h-manifest.conf"
package="$work/$CUSTOM_NAME"
mkdir -p "$package"
install -m 755 "$work/build/xmrig" "$package/"
install -m 755 "$repo"/hiveos/*.sh "$package/"
install -m 644 "$repo/hiveos/h-manifest.conf" "$repo/LICENSE" "$package/"
mkdir -p "$package/licenses"
for spec in 'libuv-v1.53.0 LICENSE' 'hwloc-2.15.0 COPYING' 'openssl-3.5.9 LICENSE.txt'; do
    read -r dependency license <<< "$spec"
    install -m 644 "$work/xmrig/scripts/build/$dependency/$license" "$package/licenses/$dependency.txt"
done
"$package/xmrig" --version
for level in 0 1; do
    "$package/xmrig" --dry-run --no-color --coin=monero -o 127.0.0.1:3333 -u x \
        --donate-level="$level" | tee "$work/dry-run.log"
    grep -Eq 'DONATE[[:space:]]+0%' "$work/dry-run.log"
done

name="$CUSTOM_NAME-$CUSTOM_VERSION.tar.gz"
tar --owner=0 --group=0 -czf "$output/$name" -C "$work" "$CUSTOM_NAME"
(cd "$output" && sha256sum "$name" > "$name.sha256")

source_dir="$work/$CUSTOM_NAME-source"
mkdir -p "$source_dir"
cp -R "$repo"/{Dockerfile,LICENSE,README.md,build.sh,hiveos,zero-fee.patch} "$source_dir/"
mkdir -p "$source_dir/.cache/sources"
cp -- "$cache"/{xmrig-v6.27.0,libuv-1.53.0,hwloc-2.15.0,openssl-3.5.9}.tar.gz "$source_dir/.cache/sources/"
tar --owner=0 --group=0 -czf "$output/$CUSTOM_NAME-source-$CUSTOM_VERSION.tar.gz" -C "$work" "$CUSTOM_NAME-source"

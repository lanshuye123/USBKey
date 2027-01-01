#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FW="$ROOT/firmware"
CONFIG="$ROOT/config/default.json"
CLEAN=0

usage() {
    echo "用法: $0 [--clean] [--config <品牌配置.json>]" >&2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --clean)
            CLEAN=1
            shift
            ;;
        --config)
            if [[ $# -lt 2 ]]; then
                usage
                exit 2
            fi
            CONFIG="$2"
            shift 2
            ;;
        --config=*)
            CONFIG="${1#--config=}"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "未知参数: $1" >&2
            usage
            exit 2
            ;;
    esac
done

if [[ ! -f "$CONFIG" ]]; then
    echo "找不到品牌配置文件: $CONFIG" >&2
    exit 1
fi
CONFIG="$(cd "$(dirname "$CONFIG")" && pwd)/$(basename "$CONFIG")"

if [[ "$CLEAN" == 1 ]]; then
    rm -rf -- "$FW/build"
fi

if [[ -z "${PICO_SDK_PATH:-}" ]]; then
    if [[ -d "$HOME/.pico-sdk/sdk/2.2.0" ]]; then
        PICO_SDK_PATH="$HOME/.pico-sdk/sdk/2.2.0"
    elif [[ -d "$HOME/.pico-sdk/sdk" ]]; then
        PICO_SDK_PATH="$(find "$HOME/.pico-sdk/sdk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
    fi
fi
if [[ -z "${PICO_SDK_PATH:-}" || ! -d "${PICO_SDK_PATH:-}" ]]; then
    echo "找不到 Pico SDK。请设置 PICO_SDK_PATH，例如：" >&2
    echo "  PICO_SDK_PATH=\$HOME/.pico-sdk/sdk/2.2.0 $0" >&2
    exit 1
fi

SDK_VERSION="$(basename "$PICO_SDK_PATH")"
CMAKE_ARGS=(
    -S "$FW"
    -B "$FW/build"
    -G "Unix Makefiles"
    -DPICO_SDK_PATH="$PICO_SDK_PATH"
    -DPICO_BOARD=waveshare_rp2350_geek
    -DCMAKE_BUILD_TYPE=MinSizeRel
    -DSHIELD_UI=ON
    -DSHIELD_FORCE_CONFIRM=ON
    -DSHIELD_FORCE_CCID_CONFIRM=ON
    -DSHIELD_BRAND_CONFIG="$CONFIG"
    # The brand config is authoritative when switching profiles; drop cached
    # USB identity values left over from a previous brand build.
    -U USB_PRODUCT_NAME
    -U USB_MANUFACTURER_NAME
    -U USB_VID
    -U USB_PID
)

# Prefer an installed picotool.  Without this the SDK's Findpicotool tries to
# clone picotool from GitHub during configure, which is unnecessary here.
if [[ -n "${PICOTOOL_DIR:-}" && -f "$PICOTOOL_DIR/picotoolConfig.cmake" ]]; then
    CMAKE_ARGS+=("-Dpicotool_DIR=$PICOTOOL_DIR")
elif [[ -f "$HOME/.pico-sdk/picotool/$SDK_VERSION/picotool/picotoolConfig.cmake" ]]; then
    CMAKE_ARGS+=("-Dpicotool_DIR=$HOME/.pico-sdk/picotool/$SDK_VERSION/picotool")
else
    FOUND_PICOTOOL="$(find "$HOME/.pico-sdk/picotool" -name picotoolConfig.cmake -print 2>/dev/null | sort -V | tail -n 1 || true)"
    if [[ -n "$FOUND_PICOTOOL" ]]; then
        CMAKE_ARGS+=("-Dpicotool_DIR=$(dirname "$FOUND_PICOTOOL")")
    fi
fi

echo "==> SDK: $PICO_SDK_PATH"
echo "==> Board: waveshare_rp2350_geek"
echo "==> Build type: MinSizeRel"
echo "==> Brand config: $CONFIG"
cmake "${CMAKE_ARGS[@]}"
cmake --build "$FW/build" -j"$(nproc)"

mkdir -p "$ROOT/dist"
cp "$FW/build/pico_fido2.uf2"  "$ROOT/dist/USB-Shield-rp2350-geek.uf2"
cp "$FW/build/pico_fido2.elf"  "$ROOT/dist/USB-Shield-rp2350-geek.elf"
cp "$FW/build/pico_fido2.bin"  "$ROOT/dist/USB-Shield-rp2350-geek.bin"
cp "$FW/build/pico_fido2.elf.map" "$ROOT/dist/USB-Shield-rp2350-geek.map"

{
    echo "RP2350-GEEK USB-Shield"
    echo "board: waveshare_rp2350_geek"
    echo "build_type: MinSizeRel"
    echo "pico_sdk: $PICO_SDK_PATH"
    echo "brand_config: $CONFIG"
    echo "built_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    if command -v arm-none-eabi-size >/dev/null 2>&1; then
        arm-none-eabi-size "$FW/build/pico_fido2.elf" | sed 's/^/size: /'
    fi
} > "$ROOT/dist/build-info.txt"

(
    cd "$ROOT/dist"
    sha256sum USB-Shield-rp2350-geek.uf2 USB-Shield-rp2350-geek.elf \
        USB-Shield-rp2350-geek.bin USB-Shield-rp2350-geek.map > SHA256SUMS
)

echo
echo "产物: $ROOT/dist/USB-Shield-rp2350-geek.uf2"
echo "请勿在未确认引脚和硬件版本前直接烧录。"

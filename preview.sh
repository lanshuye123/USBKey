#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FW="$ROOT/firmware"
CC="${CC:-gcc}"
CONFIG="$ROOT/config/default.json"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)
            if [[ $# -lt 2 ]]; then
                echo "用法: $0 [--config <品牌配置.json>]" >&2
                exit 2
            fi
            CONFIG="$2"
            shift 2
            ;;
        --config=*)
            CONFIG="${1#--config=}"
            shift
            ;;
        *)
            echo "未知参数: $1" >&2
            echo "用法: $0 [--config <品牌配置.json>]" >&2
            exit 2
            ;;
    esac
done

if [[ ! -f "$CONFIG" ]]; then
    echo "找不到品牌配置文件: $CONFIG" >&2
    exit 1
fi
CONFIG="$(cd "$(dirname "$CONFIG")" && pwd)/$(basename "$CONFIG")"

cd "$FW"
rm -rf -- build-preview/generated
python3 tools/gen_ui_assets.py --config "$CONFIG" --out-dir build-preview/generated

mkdir -p build-preview
"$CC" -std=c11 -O2 -Wall -Wextra -Werror -Isrc/shield -Ibuild-preview/generated \
    src/shield/shield_ui.c src/shield/shield_gfx.c \
    build-preview/generated/shield_brand.c \
    build-preview/generated/shield_fonts.c build-preview/generated/shield_emblem.c \
    tools/preview_frames.c -o build-preview/preview_frames

rm -rf build-preview/frames
mkdir -p build-preview/frames
./build-preview/preview_frames build-preview/frames
python3 tools/make_preview.py --frames build-preview/frames --out "$ROOT/preview" --config "$CONFIG"

echo "预览已更新: $ROOT/preview (boot.gif, overview.png, screens/)"

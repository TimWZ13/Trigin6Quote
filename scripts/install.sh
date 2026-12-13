#!/bin/bash
# ©️Trigin · Trigin6Quote 免签名安装脚本
#
# 用途：在没有 Apple 付费签名 / 公证的情况下，尽可能做到「一条命令安装」：
#   1. 自动下载 GitHub Releases 中最新版本的 DMG（curl 下载不会写入隔离属性）
#   2. 复制到 /Applications（不可写时退回到 ~/Applications，无需管理员密码）
#   3. 清除 com.apple.quarantine 隔离属性
#   4. 执行免费的 ad-hoc 签名（Apple Silicon 必需）
#   5. 启动应用
#
# 用法：
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimWZ13/Trigin6Quote/main/scripts/install.sh)"
# 或已挂载 DMG 时：
#   bash "/Volumes/Trigin6Quote/install.sh"
#
# 注意：本脚本不会修改任何系统安全设置（不会关闭 Gatekeeper）。

set -euo pipefail

APP_NAME="Trigin6Quote"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || pwd)"
TMP_DIR="$(mktemp -d)"
MOUNT_POINT=""
MOUNTED_BY_US=0

cleanup() {
    # 只卸载脚本自己挂载的 DMG，避免用户手动挂载的卷被意外弹出
    if [ "$MOUNTED_BY_US" -eq 1 ] && [ -n "$MOUNT_POINT" ] && [ -d "$MOUNT_POINT" ]; then
        hdiutil detach "$MOUNT_POINT" -quiet >/dev/null 2>&1 || true
    fi
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

# MARK: - 1. 找到 App（本地优先，其次下载最新版）

SOURCE_APP=""
if [ -d "$SCRIPT_DIR/$APP_NAME.app" ]; then
    SOURCE_APP="$SCRIPT_DIR/$APP_NAME.app"
elif [ -d "$SCRIPT_DIR/../$APP_NAME.app" ]; then
    SOURCE_APP="$SCRIPT_DIR/../$APP_NAME.app"
fi

if [ -z "$SOURCE_APP" ]; then
    echo "==> 正在获取最新版本信息…"

    API="https://api.github.com/repos/TimWZ13/Trigin6Quote/releases/latest"
    JSON="$(curl -fsSL -H 'Accept: application/vnd.github+json' \
        -H "User-Agent: Trigin6Quote-Installer" "$API" 2>/dev/null || true)"

    URL="$(printf '%s' "$JSON" \
        | grep -m1 -o '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]*\.dmg"' \
        | sed -E 's/.*"browser_download_url"[[:space:]]*:[[:space:]]*"([^"]*)"$/\1/' \
        || true)"

    if [ -z "$URL" ]; then
        echo "❌ 无法获取下载地址（可能触发了 GitHub API 限流）。"
        echo "   请打开 https://github.com/TimWZ13/Trigin6Quote/releases 手动下载 DMG，"
        echo "   再把 DMG 里的 install.sh 拖进终端运行。"
        exit 1
    fi

    echo "==> 下载 $(basename "$URL")"
    DMG="$TMP_DIR/$APP_NAME.dmg"
    curl -fL --progress-bar -o "$DMG" "$URL"

    MOUNT_POINT="$TMP_DIR/mount"
    mkdir -p "$MOUNT_POINT"
    hdiutil attach "$DMG" -nobrowse -readonly -quiet -mountpoint "$MOUNT_POINT"
    MOUNTED_BY_US=1

    # 用通配符查找，避免依赖某些 macOS 版本不支持的 find -maxdepth
    for candidate in "$MOUNT_POINT"/*.app; do
        if [ -d "$candidate" ]; then
            SOURCE_APP="$candidate"
            break
        fi
    done
    if [ -z "$SOURCE_APP" ]; then
        echo "❌ 安装包中未找到 .app"
        exit 1
    fi
fi

# MARK: - 2. 选择安装位置（优先 /Applications，无需密码时退回 ~/Applications）

if [ -w "/Applications" ]; then
    DEST_DIR="/Applications"
else
    DEST_DIR="$HOME/Applications"
    mkdir -p "$DEST_DIR"
fi
TARGET="$DEST_DIR/$(basename "$SOURCE_APP")"

echo "==> 安装到 $TARGET"

# 退出旧版本，避免替换失败
pkill -x "$APP_NAME" >/dev/null 2>&1 || true
sleep 0.5

rm -rf "$TARGET"
ditto "$SOURCE_APP" "$TARGET"

# MARK: - 3. 清除隔离属性 + ad-hoc 签名

echo "==> 清除隔离属性并执行 ad-hoc 签名（免费）…"
xattr -dr com.apple.quarantine "$TARGET" 2>/dev/null || true
codesign --force --deep --sign - "$TARGET" >/dev/null 2>&1 || true
xattr -dr com.apple.quarantine "$TARGET" 2>/dev/null || true

# MARK: - 4. 启动

echo "==> 启动 $APP_NAME"
open "$TARGET"

echo ""
echo "✅ 安装完成：$TARGET"
echo "   之后的应用内自动更新不会再触发 Gatekeeper 提示。"
echo "   ©️Trigin"

#!/bin/bash
# ©️Trigin · Trigin6Quote 发布打包脚本
#
# 用法：./scripts/build-release.sh
# 产物：dist/Trigin6Quote.v<version>.dmg（App 已做 ad-hoc 签名）
#
# 说明：ad-hoc 签名免费，可满足 Apple Silicon 的启动要求；
#      但无法替代 Apple 付费公证，首次下载安装仍建议使用 scripts/install.sh。

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(grep -m1 -o 'static let version = "[^"]*"' Trigin6Quote/Trigin6QuoteApp.swift | sed -E 's/.*"([^"]*)"/\1/')"
if [ -z "$VERSION" ]; then
    echo "❌ 无法从 Trigin6QuoteApp.swift 读取版本号"
    exit 1
fi

# Apple 的 CFBundleShortVersionString / CFBundleVersion 最多三段；
# 界面与 GitHub Release 仍使用完整四段版本号 v$VERSION。
SHORT_VERSION="$(printf '%s' "$VERSION" | cut -d. -f1-3)"
BUILD_NUMBER="$(printf '%s' "$VERSION" | tr -d '.')"

DIST="$ROOT/dist"
APP="$DIST/Trigin6Quote.app"

rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> 编译 Release (v$VERSION)…"
# 某些受限环境（CI / 沙箱）无法嵌套调用 sandbox-exec，禁用 SwiftPM 自身沙箱
swift build --disable-sandbox -c release

echo "==> 组装 .app…"
cp ".build/release/Trigin6Quote" "$APP/Contents/MacOS/Trigin6Quote"

# 图标：由 iconset 生成 .icns
if [ -d "Trigin6Quote/Resources/Images/AppIcon.iconset" ] && command -v iconutil >/dev/null 2>&1; then
    iconutil -c icns "Trigin6Quote/Resources/Images/AppIcon.iconset" \
        -o "$APP/Contents/Resources/AppIcon.icns"
fi

# SwiftPM 资源包（Bundle.module 依赖它读取图标等资源）
for bundle in .build/release/*.bundle; do
    if [ -d "$bundle" ]; then
        cp -R "$bundle" "$APP/Contents/Resources/"
    fi
done

# Info.plist
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Trigin6Quote</string>
    <key>CFBundleIdentifier</key><string>com.trigin.trigin6quote</string>
    <key>CFBundleName</key><string>Trigin6Quote</string>
    <key>CFBundleDisplayName</key><string>Trigin6Quote</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${SHORT_VERSION}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><false/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>©️Trigin 2026</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
</dict>
</plist>
PLIST

printf 'APPL????' > "$APP/Contents/PkgInfo"

# 源文件中的 FinderInfo / quarantine / provenance 会让 codesign 报
# "resource fork, Finder information, or similar detritus not allowed"
xattr -cr "$APP" 2>/dev/null || true
find "$APP" -name '._*' -delete 2>/dev/null || true

echo "==> ad-hoc 签名（免费）…"
codesign --force --deep --sign - "$APP"
if codesign --verify --deep --strict "$APP"; then
    echo "✅ 签名校验通过"
else
    echo "⚠️  签名校验未通过，但应用通常仍可运行"
fi

echo "==> 生成 DMG…"
STAGE="$DIST/dmg-stage"
mkdir -p "$STAGE"
# 用 ditto 复制，完整保留代码签名与资源分支
ditto "$APP" "$STAGE/Trigin6Quote.app"
cp "$ROOT/scripts/install.sh" "$STAGE/install.sh"
chmod +x "$STAGE/install.sh"
ln -s /Applications "$STAGE/Applications"

cat > "$STAGE/安装说明.txt" <<'TXT'
Trigin6Quote 免签名安装说明
================================

如果直接双击 App 被 macOS 拦截，请不要去「隐私与安全性」里操作，改用下面任一方式：

方式一（推荐，无需任何设置）：
打开「终端」，粘贴并回车：
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimWZ13/Trigin6Quote/main/scripts/install.sh)"

方式二（已经打开本 DMG）：
打开「终端」，把本 DMG 里的 install.sh 拖进终端，回车运行，例如：
bash "/Volumes/Trigin6Quote/install.sh"

脚本会自动完成：复制到「应用程序」→ 清除隔离属性 → ad-hoc 签名 → 启动。
它不会关闭 Gatekeeper，也不会修改任何系统安全设置。

©️Trigin
TXT

hdiutil create -volname "Trigin6Quote" \
    -srcfolder "$STAGE" \
    -ov -format UDZO \
    "$DIST/Trigin6Quote.v$VERSION.dmg"

echo ""
echo "✅ 完成：$DIST/Trigin6Quote.v$VERSION.dmg"
echo "   SHA256: $(shasum -a 256 "$DIST/Trigin6Quote.v$VERSION.dmg" | awk '{print $1}')"

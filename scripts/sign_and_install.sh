#!/usr/bin/env bash
set -euo pipefail

# 在 Mac mini 本机用 boss 自己的 $99 Apple Developer 证书签名未签名 IPA，
# 并通过 CoreDevice 无线安装到 iPhone 16 Pro Max（0 传私钥上云端、365 天不过期）。
#
# 用法：
#   ./sign_and_install.sh <unsigned.ipa> <app.mobileprovision> <widget.mobileprovision> [signing_identity] [iphone_host]

IPA_IN="${1:?missing unsigned ipa path}"
APP_PROV="${2:?missing main app .mobileprovision}"
WIDGET_PROV="${3:?missing widget extension .mobileprovision}"
SIGN_ID="${4:-}"
IPHONE_HOST="${5:-192.168.1.242:49152}"
IPHONE_UDID="${IPHONE_UDID:-00008140-001A7D563487801C}"
PMD3="$HOME/.local/share/ios-remote-ctrl/venv/bin/pymobiledevice3"

if [ -z "$SIGN_ID" ]; then
  SIGN_ID=$(security find-identity -v -p codesigning | grep -E "Apple Development|iPhone Developer|Apple Distribution" | head -n 1 | awk -F'"' '{print $2}')
fi
if [ -z "$SIGN_ID" ]; then
  echo "ERROR: Keychain 中未找到有效的 Apple Development / Distribution 签名证书，请先双击导入 .cer / .p12 证书。" >&2
  exit 1
fi
echo "Using signing identity: $SIGN_ID"

WORK=$(mktemp -d /tmp/knet-ios-sign.XXXXXX)
trap 'rm -rf "$WORK"' EXIT

unzip -q "$IPA_IN" -d "$WORK"
APP_DIR=$(find "$WORK/Payload" -maxdepth 1 -name "*.app" | head -n 1)
WIDGET_DIR=$(find "$APP_DIR/PlugIns" -maxdepth 1 -name "*.appex" | head -n 1)

# 提取两个 profile 的 entitlements 与实际 Bundle ID（自动对齐开发者后台申请的 App ID）
security cms -D -i "$APP_PROV" > "$WORK/app_prov.plist"
security cms -D -i "$WIDGET_PROV" > "$WORK/widget_prov.plist"
/usr/libexec/PlistBuddy -x -c "Print :Entitlements" "$WORK/app_prov.plist" > "$WORK/app_ent.plist"
/usr/libexec/PlistBuddy -x -c "Print :Entitlements" "$WORK/widget_prov.plist" > "$WORK/widget_ent.plist"

APP_FULL_ID=$(/usr/libexec/PlistBuddy -c "Print :Entitlements:application-identifier" "$WORK/app_prov.plist")
WIDGET_FULL_ID=$(/usr/libexec/PlistBuddy -c "Print :Entitlements:application-identifier" "$WORK/widget_prov.plist")
APP_BID="${APP_FULL_ID#*.}"
WIDGET_BID="${WIDGET_FULL_ID#*.}"
echo "Main App Bundle ID  : $APP_BID"
echo "Widget Ext Bundle ID: $WIDGET_BID"

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $APP_BID" "$APP_DIR/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $WIDGET_BID" "$WIDGET_DIR/Info.plist"

cp "$APP_PROV" "$APP_DIR/embedded.mobileprovision"
cp "$WIDGET_PROV" "$WIDGET_DIR/embedded.mobileprovision"

# 本机私密注入杭州公网中继配置（仅进已签名 IPA，永不上传公开 GitHub 仓库！）
RELAY_CFG="$HOME/.local/share/ios-remote-ctrl/state/relay_config.json"
if [ -f "$RELAY_CFG" ]; then
  cp "$RELAY_CFG" "$APP_DIR/relay_config.json"
  echo "Injected private relay_config.json into signed app bundle"
fi

# 先签内置 Frameworks（如有）→ 再签 Widget Extension → 最后签主 App
if [ -d "$APP_DIR/Frameworks" ]; then
  for fw in "$APP_DIR/Frameworks/"*; do
    [ -e "$fw" ] && codesign --force --sign "$SIGN_ID" --timestamp=none "$fw"
  done
fi
codesign --force --sign "$SIGN_ID" --entitlements "$WORK/widget_ent.plist" --timestamp=none "$WIDGET_DIR"
codesign --force --sign "$SIGN_ID" --entitlements "$WORK/app_ent.plist" --timestamp=none "$APP_DIR"

SIGNED_IPA="$HOME/.local/share/ios-remote-ctrl/KnetAITakeover-signed.ipa"
(cd "$WORK" && zip -qry "$SIGNED_IPA" Payload)
echo "Signed IPA ready: $SIGNED_IPA"

if [ "${SIGN_ONLY:-0}" = "1" ]; then
  echo "SIGN_ONLY_OK"
  exit 0
fi

echo "Installing wirelessly onto iPhone 16 Pro Max ($IPHONE_HOST)..."
"$PMD3" apps install --remotepairing-host "$IPHONE_HOST" --udid "$IPHONE_UDID" "$SIGNED_IPA"
echo "INSTALL_OK"

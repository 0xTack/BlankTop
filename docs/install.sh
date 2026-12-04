#!/bin/bash
# BlankTop · macOS one-line installer
#
#   curl -fsSL https://0xtack.github.io/BlankTop/install.sh | sh
#   curl -fsSL https://0xtack.github.io/BlankTop/install.sh | sh -s -- --version 1.2.0
#   curl -fsSL https://0xtack.github.io/BlankTop/install.sh | sh -s -- --uninstall
#
# 只做三件事：下载官方 Release、校验 SHA-256、装进 /Applications 并打开。
# BlankTop 必须放在 /Applications，系统的菜单栏白名单只对这个目录生效。

set -euo pipefail

REPO="0xTack/BlankTop"
SITE="https://0xtack.github.io/BlankTop"
APP_BUNDLE="BlankTop.app"
BUNDLE_ID="com.xa.blanktop"
DATA_DIR="$HOME/Library/Application Support/BlankTop"

VERSION=""
UNINSTALL=0
PURGE=0
OPEN_APP=1

info() { printf '\033[1;36m▸\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m✗\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
BlankTop installer

  --version <x.y.z>  安装指定版本（默认最新）
  --uninstall        卸载 App（保留配置）
  --purge            卸载并删除配置
  --no-open          安装后不自动打开
  -h, --help         显示帮助
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --version|-v) VERSION="${2:-}"; shift 2 ;;
    --uninstall)  UNINSTALL=1; shift ;;
    --purge)      UNINSTALL=1; PURGE=1; shift ;;
    --no-open)    OPEN_APP=0; shift ;;
    -h|--help)    usage; exit 0 ;;
    *)            die "未知参数：$1（--help 查看用法）" ;;
  esac
done

[ "$(uname -s)" = "Darwin" ] || die "这个脚本只支持 macOS；Windows 用户请到 Releases 下载。"

quit_running() {
  pgrep -x BlankTop >/dev/null 2>&1 || return 0
  info "退出正在运行的 BlankTop…"
  pkill -x BlankTop 2>/dev/null || true
  for _ in 1 2 3 4 5; do
    pgrep -x BlankTop >/dev/null 2>&1 || return 0
    sleep 0.4
  done
  pkill -9 -x BlankTop 2>/dev/null || true
}

if [ "$UNINSTALL" -eq 1 ]; then
  info "卸载 BlankTop…"
  quit_running
  if [ -d "/Applications/$APP_BUNDLE" ]; then
    rm -rf "/Applications/$APP_BUNDLE"
    ok "已删除 /Applications/$APP_BUNDLE"
  else
    warn "没有找到已安装的 BlankTop"
  fi
  rm -f "$HOME/Library/LaunchAgents/$BUNDLE_ID.plist"
  if [ "$PURGE" -eq 1 ]; then
    rm -rf "$DATA_DIR"
    ok "已删除配置 ${DATA_DIR}"
  else
    info "配置保留在：${DATA_DIR}（加 --purge 可一并删除）"
  fi
  exit 0
fi

# ---- 环境检查 ----
os_version=$(sw_vers -productVersion)
os_major=${os_version%%.*}
if [ "$os_major" -lt 27 ] 2>/dev/null; then
  warn "BlankTop 依赖 macOS 27 的菜单栏机制，当前系统是 ${os_version}，装了也可能用不了。"
fi

case "$(uname -m)" in
  arm64)  SUFFIX="arm64"; ARCH_LABEL="Apple Silicon" ;;
  x86_64) SUFFIX="intel"; ARCH_LABEL="Intel" ;;
  *)      die "不认识的架构：$(uname -m)" ;;
esac

info "BlankTop 安装器 · macOS ${os_version} · ${ARCH_LABEL}"

# ---- 解析版本和下载地址 ----
api_all=$(curl -fsSL --connect-timeout 10 --max-time 25 \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${REPO}/releases?per_page=30" 2>/dev/null || true)

if [ -n "$VERSION" ]; then
  ASSET="BlankTop-${VERSION}-${SUFFIX}.zip"
  URL="https://github.com/${REPO}/releases/download/v${VERSION}/${ASSET}"
else
  # Intel 版只在部分版本里发布，取最新一个带 intel 包的版本
  ASSET=""
  URL=""
  if [ "$SUFFIX" = "intel" ]; then
    line=$(printf '%s' "$api_all" | grep -o '"browser_download_url"[^,]*intel\.zip"' | head -1 || true)
  else
    line=$(printf '%s' "$api_all" | grep -o '"browser_download_url"[^,]*arm64\.zip"' | head -1 || true)
  fi
  URL=$(printf '%s' "$line" | sed 's/.*"\(https[^"]*\)".*/\1/')
fi

if [ -z "${URL:-}" ]; then
  [ "$SUFFIX" = "intel" ] && die "没有找到 Intel 版本的安装包，请到 https://github.com/${REPO}/releases 查看。"
  die "没有找到可用的安装包，请到 https://github.com/${REPO}/releases 手动下载。"
fi
ASSET="${URL##*/}"
VERSION=$(printf '%s' "$ASSET" | sed -n 's/^BlankTop-\([0-9.]*\)-.*/\1/p')

curl -fsIL --connect-timeout 10 --max-time 20 -o /dev/null "$URL" 2>/dev/null \
  || die "下载地址不可用：${URL}"

# ---- 下载 + 校验 ----
tmp=$(mktemp -d "${TMPDIR:-/tmp}/blanktop.XXXXXX")
had_old=0
backup="$tmp/previous.app"

restore_and_clean() {
  rc=$?
  if [ "$rc" -ne 0 ] && [ "$had_old" -eq 1 ] && [ ! -d "/Applications/$APP_BUNDLE" ]; then
    warn "安装中断，正在恢复上一版本…"
    ditto "$backup" "/Applications/$APP_BUNDLE" 2>/dev/null && ok "已恢复上一版本" || warn "恢复失败，请手动重新安装。"
  fi
  rm -rf "$tmp"
  exit "$rc"
}
trap restore_and_clean EXIT

info "下载 BlankTop ${VERSION}（${ARCH_LABEL}）…"
curl -fL --retry 3 --retry-delay 1 --connect-timeout 15 --progress-bar -o "$tmp/$ASSET" "$URL"

expected=$(curl -fsSL --connect-timeout 10 --max-time 15 "${SITE}/checksums.json" 2>/dev/null \
  | awk -v f="\"$ASSET\"" '
      index($0, f) {
        line = $0
        sub(/.*:[[:space:]]*"/, "", line)
        sub(/".*/, "", line)
        print line
        exit
      }
    ' || true)

if [ -n "$expected" ]; then
  actual=$(shasum -a 256 "$tmp/$ASSET" | awk '{print $1}')
  [ "$actual" = "$expected" ] || die "SHA-256 校验失败，文件可能损坏，请重试。"
  ok "SHA-256 校验通过"
else
  warn "没有找到官方校验值，跳过校验"
fi

ditto -x -k "$tmp/$ASSET" "$tmp/extract" || die "解压失败，安装包可能损坏。"
src=$(find "$tmp/extract" -maxdepth 2 -name "$APP_BUNDLE" -print -quit)
[ -n "$src" ] || die "安装包里没有找到 ${APP_BUNDLE}。"

# ---- 安装（必须在 /Applications）----
[ -w /Applications ] || die "/Applications 不可写。BlankTop 必须装在这里，系统白名单只认这个目录。"

if [ -d "/Applications/$APP_BUNDLE" ]; then
  had_old=1
  ditto "/Applications/$APP_BUNDLE" "$backup"
fi

quit_running
rm -rf "/Applications/$APP_BUNDLE"
ditto "$src" "/Applications/$APP_BUNDLE"
xattr -dr com.apple.quarantine "/Applications/$APP_BUNDLE" 2>/dev/null || true
ok "已安装：/Applications/${APP_BUNDLE}"

if [ "$OPEN_APP" -eq 1 ]; then
  open "/Applications/$APP_BUNDLE" 2>/dev/null || warn "已安装，但自动打开失败，请手动打开。"
fi

cat <<EOF

BlankTop ${VERSION} 已就绪（${ARCH_LABEL}）

下一步（只需要做一次）：
  1. 系统设置 → 隐私与安全性 → 辅助功能 → 打开「留白」
  2. 按住 ⌘，把菜单栏图标拖到开关左边；左边收起，右边保持可见
  3. 点开关试一次，或按 ⌥⌘H

  授权面板：open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
  更新：重新运行这条命令
  卸载：curl -fsSL ${SITE}/install.sh | sh -s -- --uninstall
EOF

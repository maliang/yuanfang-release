#!/usr/bin/env bash
# 元芳单平台发行脚本（补充手段；完整三端发布请使用 GitHub Actions 多平台工作流 .github/workflows/release.yml）：
#   构建当前平台 release 二进制 → 打包 yf-v<version>-<platform>.tar.gz/.zip（含 CLI+Web）与 sha256
#   → 上传 GitHub Release → 合并更新 yuanfang-release/latest.json（不丢失同版本已有平台条目）
#   → 提交并推送发行仓库 main。
#
# 用法（在 yuanfang-release 仓库克隆内运行，或通过 --release-dir 指定）：
#   scripts/publish-release.sh --repo-dir ../yuanfang-rs [--version 0.1.1] \
#       [--platform darwin-aarch64] [--notes "..."] [--min-version 0.1.0]
#
# 注意：本脚本只构建并上传当前构建机平台，不会伪造未构建平台。
# 依赖：cargo、git、gh（已登录且有 repo scope）、python3、shasum 或 sha256sum。
set -euo pipefail

RELEASE_REPO="${YF_RELEASE_REPO:-maliang/yuanfang-release}"
REPO_DIR="${YF_SOURCE_REPO:-}"
RELEASE_DIR=""
VERSION=""
PLATFORM=""
NOTES=""
MIN_VERSION="0.1.0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo-dir) REPO_DIR="$2"; shift 2 ;;
    --release-dir) RELEASE_DIR="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    --platform) PLATFORM="$2"; shift 2 ;;
    --notes) NOTES="$2"; shift 2 ;;
    --min-version) MIN_VERSION="$2"; shift 2 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
if [[ -z "$RELEASE_DIR" ]]; then
  if [[ -f "$SCRIPT_ROOT/latest.json" ]]; then
    RELEASE_DIR="$SCRIPT_ROOT"
  elif [[ -d "$SCRIPT_ROOT/../yuanfang-release" ]]; then
    RELEASE_DIR="$(cd "$SCRIPT_ROOT/../yuanfang-release" && pwd)"
  else
    echo "请通过 --release-dir 指定 yuanfang-release 仓库目录" >&2
    exit 1
  fi
fi
if [[ -z "$REPO_DIR" ]]; then
  if [[ -d "$RELEASE_DIR/../yuanfang-rs" ]]; then
    REPO_DIR="$(cd "$RELEASE_DIR/../yuanfang-rs" && pwd)"
  else
    echo "请通过 --repo-dir 指定 yuanfang-rs 源码仓库" >&2
    exit 1
  fi
fi
REPO_DIR="$(cd "$REPO_DIR" && pwd)"
RELEASE_DIR="$(cd "$RELEASE_DIR" && pwd)"

if [[ -z "$VERSION" ]]; then
  VERSION="$(awk -F'"' '/^version[[:space:]]*=/{print $2; exit}' "$REPO_DIR/Cargo.toml")"
fi
VERSION="${VERSION#v}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.-]+)?$ ]]; then
  echo "版本号非法：$VERSION" >&2
  exit 1
fi
TAG="v${VERSION}"

if [[ -z "$PLATFORM" ]]; then
  os="$(uname -s)"
  arch="$(uname -m)"
  case "$os" in
    Darwin) os="darwin" ;;
    Linux) os="linux" ;;
    MINGW*|MSYS*|CYGWIN*) os="windows" ;;
    *) echo "暂不支持的构建平台：$os" >&2; exit 1 ;;
  esac
  case "$arch" in
    arm64|aarch64) arch="aarch64" ;;
    x86_64|amd64) arch="x86_64" ;;
    *) echo "暂不支持的 CPU 架构：$arch" >&2; exit 1 ;;
  esac
  PLATFORM="${os}-${arch}"
fi

PACKAGE_SCRIPT="$SCRIPT_DIR/package-release.py"
UPDATE_SCRIPT="$SCRIPT_DIR/update-latest.py"
[[ -f "$PACKAGE_SCRIPT" ]] || PACKAGE_SCRIPT="$REPO_DIR/scripts/package-release.py"
[[ -f "$UPDATE_SCRIPT" ]] || UPDATE_SCRIPT="$REPO_DIR/scripts/update-latest.py"
if [[ ! -f "$PACKAGE_SCRIPT" || ! -f "$UPDATE_SCRIPT" ]]; then
  echo "缺少打包脚本 package-release.py / update-latest.py" >&2
  exit 1
fi

echo "==> 构建 ${REPO_DIR} (${TAG}, ${PLATFORM})"
(cd "$REPO_DIR" && cargo build --release --locked)
BIN="$REPO_DIR/target/release/yf"
if [[ "$PLATFORM" == windows-* ]]; then
  BIN="${BIN}.exe"
fi
if [[ ! -f "$BIN" ]]; then
  echo "未找到构建产物：$BIN" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
DIST_DIR="$TMP_DIR/dist"
python3 "$PACKAGE_SCRIPT" \
  --version "$VERSION" \
  --platform "$PLATFORM" \
  --binary "$BIN" \
  --out "$DIST_DIR" \
  --repo-root "$REPO_DIR"

FMT="tar.gz"
if [[ "$PLATFORM" == windows-* ]]; then FMT="zip"; fi
ASSET_NAME="yf-${TAG}-${PLATFORM}.${FMT}"
ASSET_PATH="$DIST_DIR/$ASSET_NAME"
ASSET_SHA_PATH="${ASSET_PATH}.sha256"
if [[ ! -f "$ASSET_PATH" ]]; then
  echo "未生成发行包：$ASSET_PATH" >&2
  exit 1
fi
PUBLISHED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
if [[ -z "$NOTES" ]]; then
  NOTES="元芳 ${TAG}（${PLATFORM}）发行包：yf CLI + 内嵌 Web 控制台；含 sha256 校验、自动/手动更新与失败回滚（Windows 手动替换）。"
fi

if [[ -z "$RELEASE_DIR/latest.json" && ! -d "$RELEASE_DIR/.git" ]]; then
  echo "release 仓库目录缺少 latest.json/.git：$RELEASE_DIR" >&2
  exit 1
fi

echo "==> 上传 GitHub Release 资产 ${ASSET_NAME}"
if gh release view "$TAG" --repo "$RELEASE_REPO" >/dev/null 2>&1; then
  gh release upload "$TAG" "${ASSET_PATH}#${ASSET_NAME}" "${ASSET_SHA_PATH}#${ASSET_NAME}.sha256" \
    --repo "$RELEASE_REPO" --clobber
else
  gh release create "$TAG" "${ASSET_PATH}#${ASSET_NAME}" "${ASSET_SHA_PATH}#${ASSET_NAME}.sha256" \
    --repo "$RELEASE_REPO" --title "元芳 ${TAG}" --notes "$NOTES"
fi

echo "==> 原子更新 latest.json"
python3 "$UPDATE_SCRIPT" \
  --latest "$RELEASE_DIR/latest.json" \
  --version "$VERSION" \
  --tag "$TAG" \
  --published-at "$PUBLISHED_AT" \
  --notes "$NOTES" \
  --min-version "$MIN_VERSION" \
  --dist "$DIST_DIR" \
  --repo "$RELEASE_REPO" \
  --allow-partial

if [[ -d "$RELEASE_DIR/.git" ]]; then
  (
    cd "$RELEASE_DIR"
    git add latest.json
    if ! git diff --cached --quiet; then
      git commit -m "release: ${TAG} (${PLATFORM})"
      git push origin HEAD:main
    else
      echo "latest.json 无变化，无需提交"
    fi
  )
else
  echo "提示：RELEASE_DIR 非 git 仓库，仅更新了本地 latest.json"
fi
echo "==> 完成：https://github.com/${RELEASE_REPO}/releases/download/${TAG}/${ASSET_NAME}"

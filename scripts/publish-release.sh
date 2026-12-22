#!/usr/bin/env bash
# 元芳发行发布脚本：
#   构建 release 产物 → 计算 sha256/size → 创建/更新 GitHub Release 并上传当前平台资产
#   → 原子更新 yuanfang-release 仓库 latest.json → 提交并推送发行仓库 main。
#
# 用法（在 yuanfang-release 仓库克隆内运行，或通过 --release-dir 指定）：
#   scripts/publish-release.sh --repo-dir ../yuanfang-rs [--version 0.1.0] \
#       [--platform darwin-aarch64] [--notes "..."] [--min-version 0.1.0]
#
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

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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

echo "==> 构建 ${REPO_DIR} (${TAG}, ${PLATFORM})"
(cd "$REPO_DIR" && cargo build --release --locked)
BIN="$REPO_DIR/target/release/yuanfang"
if [[ "$PLATFORM" == windows-* ]]; then
  BIN="${BIN}.exe"
fi
if [[ ! -f "$BIN" ]]; then
  echo "未找到构建产物：$BIN" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
ASSET_NAME="yuanfang-${TAG}-${PLATFORM}"
if [[ "$PLATFORM" == windows-* ]]; then
  ASSET_NAME="${ASSET_NAME}.exe"
fi
STAGED_ASSET="$TMP_DIR/$ASSET_NAME"
cp "$BIN" "$STAGED_ASSET"
chmod 755 "$STAGED_ASSET" 2>/dev/null || true

if command -v shasum >/dev/null 2>&1; then
  SHA="$(shasum -a 256 "$STAGED_ASSET" | awk '{print $1}')"
else
  SHA="$(sha256sum "$STAGED_ASSET" | awk '{print $1}')"
fi
SIZE="$(wc -c < "$STAGED_ASSET" | tr -d ' ')"
ASSET_URL="https://github.com/${RELEASE_REPO}/releases/download/${TAG}/${ASSET_NAME}"
PUBLISHED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
if [[ -z "$NOTES" ]]; then
  NOTES="元芳 ${TAG}（${PLATFORM}）发行版：更新检查、手动/自动更新、sha256 校验、原子替换与失败回滚。"
fi

if [[ -z "$RELEASE_DIR/latest.json" && ! -d "$RELEASE_DIR/.git" ]]; then
  echo "release 仓库目录缺少 latest.json/.git：$RELEASE_DIR" >&2
  exit 1
fi

echo "==> 上传 GitHub Release 资产 ${ASSET_NAME} (${SIZE} 字节, sha256 ${SHA})"
if gh release view "$TAG" --repo "$RELEASE_REPO" >/dev/null 2>&1; then
  gh release upload "$TAG" "${STAGED_ASSET}#${ASSET_NAME}" --repo "$RELEASE_REPO" --clobber
else
  gh release create "$TAG" "${STAGED_ASSET}#${ASSET_NAME}" --repo "$RELEASE_REPO" \
    --title "元芳 ${TAG}" --notes "$NOTES"
fi

echo "==> 更新 latest.json"
python3 - "$RELEASE_DIR/latest.json" "$VERSION" "$TAG" "$PUBLISHED_AT" "$NOTES" "$PLATFORM" "$ASSET_URL" "$SHA" "$SIZE" "$MIN_VERSION" <<'PY'
import json, os, sys
(path, version, tag, published_at, notes, platform, url, sha, size, min_version) = sys.argv[1:]
data = {}
if os.path.exists(path):
    try:
        data = json.load(open(path, encoding="utf-8"))
    except Exception:
        data = {}
if data.get("version") != version:
    assets = {}
else:
    assets = data.get("assets") if isinstance(data.get("assets"), dict) else {}
assets[platform] = {"url": url, "sha256": sha, "size": int(size)}
data.update({
    "version": version,
    "tag": tag,
    "published_at": published_at,
    "notes": notes,
    "min_version": min_version,
    "assets": assets,
})
with open(path, "w", encoding="utf-8") as f:
    f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
PY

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
echo "==> 完成：${ASSET_URL}"

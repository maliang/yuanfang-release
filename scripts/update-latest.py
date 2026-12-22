#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""原子合并/生成 yuanfang-release/latest.json。

- 读取 dist 目录下所有 meta-<platform>.json（同一版本）。
- 若已有 latest.json 版本与本次一致，则保留本次未重新发布的其它平台条目（单平台补发不丢失已有平台）；
  若版本变化，则以本次多平台构建的资产重建 assets。
- 原子写入：同目录临时文件 + os.replace。
- 可要求必须包含完整平台集合（--require-platforms），缺失时不写入并失败。

用法：
  python scripts/update-latest.py --latest ../yuanfang-release/latest.json --version 0.1.1 \
      --dist dist --notes "..." --min-version 0.1.0 \
      --require-platforms darwin-aarch64,darwin-x86_64,linux-x86_64,windows-x86_64
"""

import argparse
import datetime
import json
import os
import sys
import tempfile
from pathlib import Path

DEFAULT_PLATFORMS = [
    "darwin-aarch64",
    "darwin-x86_64",
    "linux-x86_64",
    "windows-x86_64",
]


def load_existing(path: Path):
    if not path.is_file():
        return {}
    try:
        with path.open("r", encoding="utf-8") as f:
            data = json.load(f)
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--latest", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--tag", default="")
    ap.add_argument("--published-at", default="")
    ap.add_argument("--notes", default="")
    ap.add_argument("--notes-file", default="")
    ap.add_argument("--min-version", default="0.1.0")
    ap.add_argument("--dist", required=True)
    ap.add_argument("--repo", default="maliang/yuanfang-release")
    ap.add_argument("--require-platforms", default="")
    ap.add_argument("--allow-partial", action="store_true")
    args = ap.parse_args()

    version = args.version.strip().lstrip("vV")
    tag = args.tag or ("v" + version)
    latest_path = Path(args.latest)
    dist = Path(args.dist)
    existing = load_existing(latest_path)
    same_version = existing.get("version") == version
    assets = dict(existing.get("assets") or {}) if same_version else {}

    metas = []
    for meta_file in sorted(dist.glob("meta-*.json")):
        try:
            meta = json.loads(meta_file.read_text(encoding="utf-8"))
        except Exception as exc:
            raise SystemExit("读取 {} 失败：{}".format(meta_file, exc))
        if meta.get("version") != version:
            continue
        metas.append(meta)
    if not metas:
        raise SystemExit("dist 中没有版本 {} 的 meta-*.json".format(version))

    for meta in metas:
        platform = meta["platform"]
        asset = meta["asset"]
        name = asset["name"]
        assets[platform] = {
            "url": "https://github.com/{}/releases/download/{}/{}".format(args.repo, tag, name),
            "sha256": asset["sha256"],
            "size": int(asset["size"]),
        }
        print("  asset {} -> {} ({} bytes)".format(platform, name, asset["size"]))

    required = [p.strip() for p in args.require_platforms.split(",") if p.strip()]
    if required:
        missing = [p for p in required if p not in assets]
        if missing:
            raise SystemExit(
                "latest.json 缺少必需平台资产：{}（已具备：{}）；拒绝写入".format(
                    ", ".join(missing), ", ".join(sorted(assets))
                )
            )
    else:
        missing = [p for p in DEFAULT_PLATFORMS if p not in assets]
        if missing:
            print(
                "提示：当前清单尚未覆盖平台 {}（单平台发布不会伪造未构建平台；请用多平台工作流发布完整版本）".format(
                    ", ".join(missing)
                ),
                file=sys.stderr,
            )

    published_at = args.published_at
    if not published_at:
        if same_version and existing.get("published_at"):
            published_at = existing["published_at"]
        else:
            published_at = (
                datetime.datetime.now(datetime.timezone.utc)
                .replace(microsecond=0)
                .isoformat()
                .replace("+00:00", "Z")
            )
    notes = args.notes
    if args.notes_file:
        notes = Path(args.notes_file).read_text(encoding="utf-8").strip()
    if not notes.strip():
        notes = existing.get("notes", "")
    data = {
        "version": version,
        "tag": tag,
        "published_at": published_at,
        "notes": notes,
        "min_version": args.min_version,
        "assets": {k: assets[k] for k in sorted(assets)},
    }

    latest_path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".latest-", suffix=".tmp", dir=str(latest_path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_name, str(latest_path))
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    print("latest.json 已更新：{} ({})".format(latest_path, version))


if __name__ == "__main__":
    main()

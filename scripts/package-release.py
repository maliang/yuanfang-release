#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""打包单个平台的元芳发行资产（CLI + 内嵌 Web 控制台）。

产物：
  yf-v<version>-<platform>.tar.gz / .zip   平台发行包（含 yf、yuanfang 兼容别名、README/LICENSE/VERSION、启动脚本）
  yf-v<version>-<platform>.<ext>.sha256    发行包校验文件
  meta-<platform>.json                     供 update-latest.py 生成 latest.json 的元数据

用法：
  python scripts/package-release.py --version 0.1.1 --platform linux-x86_64 \
      --binary target/x86_64-unknown-linux-gnu/release/yf --out dist [--format tar.gz|zip]
"""

import argparse
import hashlib
import json
import os
import platform as py_platform
import shutil
import stat
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def sha256_file(path: Path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def quickstart(version: str, platform: str, is_windows: bool) -> str:
    if is_windows:
        return """# 元芳 {version}（{platform}）快速开始

本包同时提供 **CLI（`yf.exe`）与内嵌 Web 控制台**，不需要额外安装 Node/Python/浏览器运行时。

## 解压与运行

```powershell
Expand-Archive .\\yf-v{version}-{platform}.zip -DestinationPath .
cd yf-v{version}-{platform}
.\\yf.exe --help
.\\yf.exe serve
```

启动后在浏览器访问 <http://127.0.0.1:8848> 打开 Web 控制台（数据默认位于 `%USERPROFILE%\\.yuanfang-rs`，可用 `--data-dir` 修改）。

- `yuanfang.exe` 是兼容旧命令的别名，与 `yf.exe` 功能相同。
- 双击/执行 `start-web.cmd` 可直接启动 `yf.exe serve`。
- 可选安装：在 PowerShell 中执行 `powershell -ExecutionPolicy Bypass -File .\\install.ps1`，复制到用户目录并提示 PATH 配置。

## 更新说明

- `yf update check` 可检查公开发行版本。
- Windows 不支持原地自动替换正在运行的 exe：`yf update apply` 会明确提示；请下载新版本 zip、校验 sha256，退出元芳后解压并用新 `yf.exe` 替换原文件（或运行安装脚本覆盖安装）。
""".format(version=version, platform=platform)
    return """# 元芳 {version}（{platform}）快速开始

本包同时提供 **CLI（`yf`）与内嵌 Web 控制台**，单个可执行文件即可运行，不需要额外安装前端或运行时。

## 解压与运行

```bash
tar -xzf yf-v{version}-{platform}.tar.gz
cd yf-v{version}-{platform}
./yf --help
./yf serve --data-dir ~/.yuanfang-rs
```

启动后在浏览器访问 <http://127.0.0.1:8848> 打开 Web 控制台（绑定地址/端口可用 `--bind`/`--port` 调整）。

- `yuanfang` 是指向 `yf` 的兼容别名；`./yuanfang ...` 与 `./yf ...` 等价。
- `./start-web.sh` 等价于 `./yf serve "$@"`。
- 可执行文件已包含 Web 控制台静态资源（`/`、`/app.js`、`/style.css`），无需单独的 `web/` 目录。

## 更新说明

- `yf update check` 只读检查公开发行版本与平台资产。
- macOS / Linux 支持 `yf update apply --yes` 自动下载、校验 sha256、原子替换并备份旧版本、失败自动回滚；更新包为 tar.gz，会从中提取 `yf` 可执行文件。
- Windows 仅支持检查与手动替换（见发行页 zip 包与 sha256）。
""".format(version=version, platform=platform)


def write_text(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def make_stage(args, is_windows: bool, stage_root: Path) -> Path:
    folder = stage_root / ("yf-v{}-{}".format(args.version, args.platform))
    folder.mkdir(parents=True, exist_ok=True)
    binary_src = Path(args.binary)
    if not binary_src.is_file():
        raise SystemExit("构建产物不存在：{}".format(binary_src))
    bin_name = "yf.exe" if is_windows else "yf"
    alias_name = "yuanfang.exe" if is_windows else "yuanfang"
    dst_bin = folder / bin_name
    shutil.copy2(str(binary_src), str(dst_bin))
    if not is_windows:
        dst_bin.chmod(dst_bin.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)

    if is_windows:
        shutil.copy2(str(dst_bin), str(folder / alias_name))
        write_text(
            folder / "start-web.cmd",
            '@echo off\r\n"%~dp0yf.exe" serve %*\r\n',
        )
        write_text(
            folder / "install.ps1",
            """param([string]$InstallDir = "$env:LOCALAPPDATA\\Programs\\yf")
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -Force (Join-Path $PSScriptRoot "yf.exe") (Join-Path $InstallDir "yf.exe")
Copy-Item -Force (Join-Path $PSScriptRoot "yuanfang.exe") (Join-Path $InstallDir "yuanfang.exe")
Write-Host "已安装到 $InstallDir"
Write-Host "请将该目录加入 PATH，然后运行: yf serve"
""",
        )
    else:
        alias = folder / alias_name
        try:
            os.symlink("yf", str(alias))
        except OSError:
            shutil.copy2(str(dst_bin), str(alias))
        launcher = folder / "start-web.sh"
        write_text(launcher, '#!/bin/sh\nDIR="$(cd "$(dirname "$0")" && pwd)"\nexec "$DIR/yf" serve "$@"\n')
        launcher.chmod(0o755)

    write_text(folder / "VERSION", args.version + "\n")
    write_text(folder / "QUICKSTART.md", quickstart(args.version, args.platform, is_windows))

    for name in ("README.md", "LICENSE"):
        src = Path(args.repo_root) / name
        if src.is_file():
            shutil.copy2(str(src), str(folder / name))
    return folder


def make_tar_gz(folder: Path, archive: Path):
    with tarfile.open(str(archive), "w:gz", format=tarfile.GNU_FORMAT) as tf:
        tf.add(str(folder), arcname=folder.name, recursive=True)


def make_zip(folder: Path, archive: Path):
    with zipfile.ZipFile(str(archive), "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for path in sorted(folder.rglob("*")):
            arcname = "{}/{}".format(folder.name, path.relative_to(folder).as_posix())
            if path.is_dir():
                zf.write(str(path), arcname)
            elif path.is_symlink():
                # Windows zip 不依赖符号链接；alias 已作为普通文件复制
                continue
            else:
                zf.write(str(path), arcname)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True)
    ap.add_argument("--platform", required=True)
    ap.add_argument("--binary", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--format", dest="fmt", choices=["tar.gz", "zip"], default=None)
    ap.add_argument("--repo-root", default=str(ROOT))
    args = ap.parse_args()

    args.version = args.version.strip().lstrip("vV")
    is_windows = args.platform.startswith("windows-")
    fmt = args.fmt or ("zip" if is_windows else "tar.gz")
    if is_windows and fmt != "zip":
        raise SystemExit("Windows 平台必须打包为 zip")
    if not is_windows and fmt != "tar.gz":
        raise SystemExit("macOS/Linux 平台必须打包为 tar.gz")

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="yf-pkg-") as tmp:
        stage_root = Path(tmp)
        folder = make_stage(args, is_windows, stage_root)
        archive_name = "yf-v{}-{}.{}".format(args.version, args.platform, fmt)
        archive_path = out / archive_name
        if fmt == "tar.gz":
            make_tar_gz(folder, archive_path)
        else:
            make_zip(folder, archive_path)

    digest = sha256_file(archive_path)
    size = archive_path.stat().st_size
    (out / (archive_name + ".sha256")).write_text(
        "{}  {}\n".format(digest, archive_name), encoding="utf-8"
    )
    binary_path = Path(args.binary)
    meta = {
        "platform": args.platform,
        "version": args.version,
        "format": fmt,
        "asset": {
            "name": archive_name,
            "sha256": digest,
            "size": size,
        },
        "binary": {
            "name": "yf.exe" if is_windows else "yf",
            "sha256": sha256_file(binary_path),
            "size": binary_path.stat().st_size,
        },
        "web": {"mode": "embedded", "command": "yf serve", "url": "http://127.0.0.1:8848"},
    }
    meta_path = out / "meta-{}.json".format(args.platform)
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        "packaged {} ({} bytes, sha256 {}) for {}".format(
            archive_name, size, digest, args.platform
        )
    )


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        sys.exit(0)

# 元芳发行渠道（yuanfang-release）

元芳（Yuanfang，官方 CLI 简称 `yf`；`yuanfang` 保留为兼容别名）的**正式公开发行渠道**：本仓库维护发行清单 `latest.json` 与各平台发布产物（GitHub Release）。元芳守护进程通过以下 raw URL 检查版本：

```
https://raw.githubusercontent.com/maliang/yuanfang-release/main/latest.json
```

> 本仓库只发布可执行发行产物与更新清单，不包含私有源码。源码仓库：`git@github.com:maliang/yuanfang-rs.git`（私有）。

## latest.json 字段规范

```json
{
  "version": "0.1.0",
  "tag": "v0.1.0",
  "published_at": "2026-12-22T00:00:00Z",
  "notes": "版本更新说明",
  "min_version": "0.1.0",
  "assets": {
    "darwin-aarch64": {
      "url": "https://github.com/maliang/yuanfang-release/releases/download/v0.1.0/yf-v0.1.0-darwin-aarch64",
      "sha256": "<64 位十六进制小写 sha256>",
      "size": 12151600
    }
  }
}
```

- `version`（必填）：语义化版本 `major.minor.patch[-prerelease][+build]`，与客户端 `CARGO_PKG_VERSION` 比较。
- `tag`：对应 GitHub Release tag（约定 `v<version>`）。
- `published_at`：UTC RFC3339 发布时间。
- `notes`：给用户看的更新说明（纯文本/Markdown）。
- `min_version`（可选）：最低可直接更新的当前版本；低于此版本的客户端需手动下载完整安装包。
- `assets`（必填，按平台对象）：键为平台标识，值为 `{url, sha256, size}`：
  - `url`：必须为 HTTPS、公网主机（默认白名单 `github.com` / `raw.githubusercontent.com` / `objects.githubusercontent.com` / `release-assets.githubusercontent.com` / `codeload.github.com`）；禁止回环/私网/IP 字面量。
  - `sha256`：64 位十六进制，客户端下载后强制校验。
  - `size`：字节数，客户端强制校验大小与下载上限（默认 200 MiB）。

## 版本 / 资产命名规范

- 版本：`MAJOR.MINOR.PATCH`，Git tag 为 `v<version>`（例如 `v0.1.0`）。
- 平台标识：`<os>-<arch>`，目前客户端支持自动替换的平台：
  - `darwin-aarch64`（macOS Apple Silicon）
  - `darwin-x86_64`（macOS Intel）
  - `linux-x86_64`
  - `linux-aarch64`
  - `windows-x86_64`（清单可发布，但客户端不会原地替换运行中的 exe，需手动安装）
- 资产文件名：`yf-v<version>-<platform>`（Windows 为 `yf-v<version>-windows-x86_64.exe`），内容为可直接执行的 release 二进制（非归档包）。历史 `v0.1.0` 资产仍使用旧命名 `yuanfang-v0.1.0-*`，其 `latest.json` 记录保持不变。
- 发布时必须先上传 GitHub Release 资产，再让 `latest.json` 中的 URL/sha256/size 与之对应；`latest.json` 始终指向当前版本可用资产。

## 发布步骤

在已安装 `cargo`、`git`、`gh`（已登录且有 `repo` scope）、`python3` 的机器上：

```bash
# 1) 克隆本发行仓库（建议与 yuanfang-rs 源码仓库同级）
git clone git@github.com:maliang/yuanfang-release.git
cd yuanfang-release

# 2) 更新元芳版本号并提交/验证源码后执行发布脚本
#    脚本会：cargo build --release --locked → 计算 sha256/size → 创建/更新 GitHub Release 并上传当前平台资产
#          → 生成/更新 latest.json → 提交并推送 main
scripts/publish-release.sh --repo-dir ../yuanfang-rs --version 0.1.0

# 可选参数：--platform darwin-aarch64 --notes "..." --min-version 0.1.0 --release-dir .
```

手动发布等价流程：

```bash
(cd ../yuanfang-rs && cargo build --release --locked)
cp ../yuanfang-rs/target/release/yf /tmp/yf-v0.2.0-darwin-aarch64
gh release create v0.2.0 /tmp/yf-v0.2.0-darwin-aarch64 \
  --repo maliang/yuanfang-release --title "元芳 v0.2.0" --notes "更新说明"
# 计算 sha256/size，更新 latest.json 的 version/tag/published_at/notes/min_version/assets，提交推送 main
```

发布检查清单：

- [ ] 资产已上传且匿名 HTTPS 可下载，大小与 sha256 与 `latest.json` 一致。
- [ ] `latest.json` 为合法 JSON，raw URL 可公开访问（`curl -fsSL https://raw.githubusercontent.com/maliang/yuanfang-release/main/latest.json`）。
- [ ] `yf update check`（兼容别名 `yuanfang update check` 等价）能显示当前版本与最新版本；版本比较正确（`version` > 客户端版本才提示更新）。
- [ ] 仓库保持 PUBLIC；不要提交密钥、token 或私有源码。

## 客户端使用

- 配置：`config.json` 的 `update` 段（旧配置缺省使用默认值）：
  - `enabled=true`、`manifest_url` 默认本仓库 raw `latest.json`，也支持配置 `repo`/`channel` 生成地址；
  - `timeout_secs=15`、`auto_check=true`、`check_interval_secs=21600`；
  - `auto_apply=false`（默认谨慎关闭；开启后自动下载校验并替换当前可执行文件、受控重启）；
  - `max_manifest_bytes` / `max_download_bytes` / `allowed_hosts`。
- CLI：`yf update check [--json]`（只读）、`yf update apply --yes [--no-restart]`（管理员/显式确认）；`yuanfang` 为等价兼容别名。
- HTTP：`GET /update/status`、`GET /update/check`、`POST /update/apply`（管理员并审计）。
- Web：顶栏版本/更新按钮与「设置 → 版本更新」显示当前版本、有可用更新提示、检查更新、立即更新（member 只读）。
- 安全：仅 HTTPS 公网白名单主机，禁用清单重定向；资产下载限制重定向与大小、强制 sha256；替换可执行文件前确认目标路径与权限，原子替换并备份旧版，失败自动回滚；不经 shell 执行。

## 链接

- 元芳源码仓库（私有）：<https://github.com/maliang/yuanfang-rs>
- 插件市场：<https://github.com/maliang/yuanfang-plugin-market>
- 应用市场：<https://github.com/maliang/yuanfang-app-market>

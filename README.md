# 元芳发行渠道（yuanfang-release）

元芳（Yuanfang，官方 CLI 简称 **`yf`**；`yuanfang` 保留为兼容别名/兼容二进制）的**正式公开发行渠道**：本仓库维护发行清单 `latest.json` 与各平台发布产物（GitHub Release）。客户端通过以下 raw URL 检查版本：

```
https://raw.githubusercontent.com/maliang/yuanfang-release/main/latest.json
```

> 本仓库只发布可执行发行产物与更新清单，不包含私有源码。源码仓库：`git@github.com:maliang/yuanfang-rs.git`（私有）。
>
> 当前最新发行：**`v0.3.0`**（Tauri v2 桌面壳、MCP stdio 最小运行时、云端 SMTP/Stripe 生产化、Windows 自动更新；`latest.json` 的 `version=0.3.0`）。详细说明见 Release 页 `v0.3.0` 与 `latest.json.notes`。

## 三端资产矩阵（CLI + Web 一体）

每个平台归档包同时包含 **`yf` CLI** 与 **内嵌 Web 控制台**（`yf serve` 提供 `/`、`/app.js`、`/style.css`，无需额外安装前端运行时），并附带 `README.md`、`LICENSE`、`VERSION`、`QUICKSTART.md` 与平台启动脚本：

| 平台键（latest.json） | 归档资产命名 | 包内文件 | 启动方式 |
| --- | --- | --- | --- |
| `linux-x86_64` | `yf-v<version>-linux-x86_64.tar.gz` | `yf`、`yuanfang`（兼容别名）、`README.md`、`LICENSE`、`VERSION`、`QUICKSTART.md`、`start-web.sh` | `./yf serve` → <http://127.0.0.1:8848> |
| `windows-x86_64` | `yf-v<version>-windows-x86_64.zip` | `yf.exe`、`yuanfang.exe`（兼容别名）、`README.md`、`LICENSE`、`VERSION`、`QUICKSTART.md`、`start-web.cmd`、`install.ps1` | `yf.exe serve` → <http://127.0.0.1:8848> |
| `darwin-aarch64` | `yf-v<version>-darwin-aarch64.tar.gz` | 同 Linux（macOS Apple Silicon） | `./yf serve` → <http://127.0.0.1:8848> |
| `darwin-x86_64` | `yf-v<version>-darwin-x86_64.tar.gz` | 同 Linux（macOS Intel） | `./yf serve` → <http://127.0.0.1:8848> |

每个归档同时发布 `*.sha256` 校验文件，Release 另附汇总 `SHA256SUMS`。历史 `v0.1.0` 仅有 `darwin-aarch64` 裸二进制 `yuanfang-v0.1.0-darwin-aarch64`（旧格式，更新器仍兼容读取）。

**可选桌面壳（v0.3.0 起）**：`Yuanfang_0.3.0_aarch64.dmg`（macOS aarch64，Tauri v2 原生壳，**未签名、未公证**，不写入 `latest.json` 的 `assets`，不改变 `yf` 更新通道）。Windows `.msi`/NSIS 与 Linux `.deb`/AppImage 打包配置齐全，需在对应平台或可选 `desktop.yml` 手动 job 构建；壳不自动替换自身，升级桌面壳请重新安装新版本安装包。

### 安装与运行

**Linux / macOS：**

```bash
# 以 v0.3.0 / linux-x86_64 为例（macOS 换成 darwin-aarch64 或 darwin-x86_64）
curl -fLO https://github.com/maliang/yuanfang-release/releases/download/v0.3.0/yf-v0.3.0-linux-x86_64.tar.gz
curl -fLO https://github.com/maliang/yuanfang-release/releases/download/v0.3.0/yf-v0.3.0-linux-x86_64.tar.gz.sha256
sha256sum -c yf-v0.3.0-linux-x86_64.tar.gz.sha256   # macOS 可用 shasum -a 256 -c
tar -xzf yf-v0.3.0-linux-x86_64.tar.gz
cd yf-v0.3.0-linux-x86_64
./yf --help
./yf serve --data-dir ~/.yuanfang-rs
# 浏览器打开 http://127.0.0.1:8848/ 使用 Web 控制台
```

**Windows（PowerShell）：**

```powershell
Invoke-WebRequest -Uri https://github.com/maliang/yuanfang-release/releases/download/v0.3.0/yf-v0.3.0-windows-x86_64.zip -OutFile yf-v0.3.0-windows-x86_64.zip
Invoke-WebRequest -Uri https://github.com/maliang/yuanfang-release/releases/download/v0.3.0/yf-v0.3.0-windows-x86_64.zip.sha256 -OutFile yf-v0.3.0-windows-x86_64.zip.sha256
# 校验：Get-FileHash .\yf-v0.3.0-windows-x86_64.zip -Algorithm SHA256 并与 .sha256 内容比对
Expand-Archive .\yf-v0.3.0-windows-x86_64.zip -DestinationPath .
cd yf-v0.3.0-windows-x86_64
.\yf.exe --help
.\yf.exe serve
# 或运行 .\start-web.cmd；浏览器打开 http://127.0.0.1:8848/
# 可选安装到用户目录：powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`yuanfang` / `yuanfang.exe` 为兼容旧命令的别名，与 `yf` 功能完全一致。

## latest.json 字段规范

```json
{
  "version": "0.1.1",
  "tag": "v0.3.0",
  "published_at": "2026-12-22T10:00:00Z",
  "notes": "版本更新说明",
  "min_version": "0.1.0",
  "assets": {
    "darwin-aarch64": {
      "url": "https://github.com/maliang/yuanfang-release/releases/download/v0.3.0/yf-v0.3.0-darwin-aarch64.tar.gz",
      "sha256": "<64 位十六进制小写 sha256>",
      "size": 12168080
    }
  }
}
```

- `version`（必填）：语义化版本 `major.minor.patch[-prerelease][+build]`，与客户端 `CARGO_PKG_VERSION` 比较。
- `tag`：对应 GitHub Release tag（约定 `v<version>`）。
- `published_at`：UTC RFC3339 发布时间。
- `notes`：给用户看的更新说明（纯文本/Markdown）。
- `min_version`（可选）：最低可直接更新的当前版本；低于此版本的客户端需手动下载完整安装包。
- `assets`（必填，按平台对象）：键与客户端 `current_platform()` 一致：`darwin-aarch64`、`darwin-x86_64`、`linux-x86_64`、`windows-x86_64`（可扩展其它平台，最多 64 个）；值为 `{url, sha256, size}`：
  - `url`：必须为 HTTPS、公网主机（默认白名单 `github.com` / `raw.githubusercontent.com` / `objects.githubusercontent.com` / `release-assets.githubusercontent.com` / `codeload.github.com`）；禁止回环/私网/IP 字面量。指向该平台归档包（tar.gz/zip，含 CLI+Web）。
  - `sha256`：64 位十六进制，客户端下载后强制校验。
  - `size`：字节数，客户端强制校验大小与下载上限（默认 200 MiB）。

## 发布流程（推荐：GitHub Actions 多平台矩阵）

正式发布在源码仓库 `maliang/yuanfang-rs` 使用 `.github/workflows/release.yml`：

1. 更新 `Cargo.toml` 的 `version` 并提交到 `master`；
2. 在 Actions 页面 / CLI 手动触发（项目级 Actions 每日最多 2 次配额；`release.yml` 仅 `workflow_dispatch`，不随 tag push 自动触发）：`gh workflow run release.yml --repo maliang/yuanfang-rs --ref master -f version=<version>`；配额不可用时按 `scripts/package-release.py` + `scripts/update-latest.py` 在各平台/交叉工具链本地构建四平台资产后发布，不伪造未构建平台；发布后仍需打 `v<version>` tag 供资产 URL 与审计引用；
3. 工作流在 ubuntu（linux-x86_64）、macos-15（darwin-aarch64 arm64）、macos-15-intel（darwin-x86_64）、windows（windows-x86_64）矩阵执行 `cargo build --release --locked`，由 `scripts/package-release.py` 打包归档并生成 sha256；
4. `publish` job 校验四个平台资产齐全与 sha256，上传到本仓库 GitHub Release `v<version>`，再用 `scripts/update-latest.py` **原子生成/合并 `latest.json`**（要求四平台齐全才写入；同版本补发时保留已有其它平台条目）并推送 `main`；
5. 在 `maliang/yuanfang-rs` 仓库需配置 Actions secret **`YF_RELEASE_TOKEN`**：对 `maliang/yuanfang-release` 有 `repo` 写权限的 token（本仓库 PRIVATE secrets 不提交到公开仓库）。

工作流不会在单机上伪造未构建平台；任一平台构建失败则不会进入发布步骤，`latest.json` 保持不变。

### 本地单平台补充脚本

```bash
git clone git@github.com:maliang/yuanfang-release.git
cd yuanfang-release
scripts/publish-release.sh --repo-dir ../yuanfang-rs --version <x.y.z> \
  --notes "更新说明" --min-version 0.1.0
```

- 仅构建**当前机器平台**（`cargo build --release --locked`）→ `scripts/package-release.py` 打包 `yf-v<version>-<platform>.tar.gz/.zip` + `.sha256` → 上传 GitHub Release → `scripts/update-latest.py` 合并更新 `latest.json`（同版本保留其它平台条目）→ 提交推送 `main`。
- 需要完整三端发布时请使用上面的 Actions 工作流，不要用单机脚本伪造其它平台。

### 校验方式

```bash
# 1) latest.json 可公开匿名访问且为合法 JSON
curl -fsSL https://raw.githubusercontent.com/maliang/yuanfang-release/main/latest.json | python3 -m json.tool

# 2) 下载资产并核对 sha256 / 大小（示例 darwin-aarch64）
TAG=v0.3.0; PLAT=darwin-aarch64
curl -fLO "https://github.com/maliang/yuanfang-release/releases/download/$TAG/yf-$TAG-$PLAT.tar.gz"
shasum -a 256 -c "yf-$TAG-$PLAT.tar.gz.sha256"   # Linux 用 sha256sum -c
wc -c "yf-$TAG-$PLAT.tar.gz"                      # 与 latest.json 的 size 对比

# 3) 查看 Release 三端资产与 sha256 文件
gh release view "$TAG" --repo maliang/yuanfang-release
```

## 客户端更新支持范围与限制

- **检查**：`yf update check [--json]`（兼容 `yuanfang update check`）按当前编译平台键选择 `latest.json` 的 `assets` 条目；`GET /update/status`、`GET /update/check` 等价。
- **Linux / macOS（自动替换，完整回滚）**：`yf update apply --yes [--no-restart]`（管理员/显式确认）下载归档 → 强制校验大小与 sha256 → 在内存中从 tar.gz 提取 `yf`（限制成员数与解压大小，不落盘解包，兼容旧版裸二进制）→ 校验目标文件/目录可写 → 原子替换并备份旧版到 `updates/backups/` → 替换后校验失败自动回滚；安排重启时复用内置发行更新重启助手（健康检查失败自动切回上一 release）。`config.json update.auto_apply=true` 可开启后台自动更新（默认关闭）。
- **Windows（自动替换 + 回滚，未验证代码签名/公证）**：`update check` 匹配 `windows-x86_64` 资产；`update apply --yes`（必须重启，拒绝 `--no-restart`）下载 `yf-v<version>-windows-x86_64.zip` 校验大小与 sha256 → 内存安全解析 zip（仅 stored/deflate，限制条目数/解压大小，拒绝路径穿越/加密/多卷）提取 `yf.exe` → 备份当前 `yf.exe` 到 `updates/backups/` 并校验旧版 sha256 → 启动独立辅助进程 `_windows-update-helper`（固定参数、不经 shell）→ 等待并结束旧进程后移开旧文件再换入新 `yf.exe`、校验 sha256 → 重启 `serve` 并轮询 `/health`；替换/校验/启动/健康检查失败自动回滚旧 `yf.exe`、切回上一 release 并写审计。**不验证代码签名/公证（不伪造 Authenticode/公证能力）**。非 Windows 宿主会拒绝 Windows 原地更新并给出手动备用指引：下载 zip、`Get-FileHash`/`certutil` 校验 sha256、退出后 `Expand-Archive` 替换 `yf.exe` 或运行 `install.ps1`。
- **安全约束**：清单与资产仅 HTTPS + 白名单公网主机；禁止回环/私网/IP 字面量；清单禁止重定向，资产下载最多 3 次重定向并逐跳复验与公网地址钉住；强制大小上限与 sha256 校验；不经 shell 执行；更新请求失败不影响守护进程。
- **最低版本**：当前版本低于 `min_version` 时提示手动下载完整安装包；`auto_apply` 默认关闭。

## 客户端使用（配置与入口）

- `config.json` 的 `update` 段（旧配置缺省使用默认值）：
  - `enabled=true`、`manifest_url` 默认本仓库 raw `latest.json`，也支持配置 `repo`/`channel` 生成地址；
  - `timeout_secs=15`、`auto_check=true`、`check_interval_secs=21600`；
  - `auto_apply=false`（默认谨慎关闭；开启后自动下载校验并替换当前可执行文件、受控重启）；
  - `max_manifest_bytes` / `max_download_bytes` / `allowed_hosts`。
- CLI：`yf update check [--json]`（只读）、`yf update apply --yes [--no-restart]`（管理员/显式确认）；`yuanfang` 为等价兼容别名。
- HTTP：`GET /update/status`、`GET /update/check`、`POST /update/apply`（管理员并审计）。
- Web：顶栏版本/更新按钮与「设置 → 版本更新」显示当前版本、有可用更新提示、检查更新、立即更新（member 只读）。

## 发布检查清单

- [ ] 四个平台资产（win/linux/mac arm64/mac x86_64）均已上传，归档包含 `yf` CLI 与内嵌 Web（`yf serve` 可访问 Web 控制台），并附 `.sha256` 与 `SHA256SUMS`。
- [ ] 资产匿名 HTTPS 可下载，大小与 sha256 与 `latest.json` 一致。
- [ ] `latest.json` 为合法 JSON，包含全部平台 `assets` 条目且 raw URL 可公开访问。
- [ ] 在可用平台实际运行 `yf --help`、`yf serve`，并验证 `yf update check/apply` 的平台资产选择（mock/端到端测试覆盖）。
- [ ] 仓库保持 PUBLIC；不要提交密钥、token 或私有源码。

## 链接

- 元芳源码仓库（私有）：<https://github.com/maliang/yuanfang-rs>
- 插件市场：<https://github.com/maliang/yuanfang-plugin-market>
- 应用市场：<https://github.com/maliang/yuanfang-app-market>

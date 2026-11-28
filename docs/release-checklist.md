# 发布清单（v0.1.x）

发布前必须全绿：

> CI 的 `HB_RELEASE_VERSION` 是产物验证目标（可以是 rc），`HB_UPGRADE_FROM`/`HB_UPGRADE_TO` 是稳定升级对；
> 每个 release job 会下载 `HB_RELEASE_VERSION` 的 zip，校验 SHA256、解压并跑二进制 smoke，
> 再用稳定版执行旧版 → 新版升级。发布新版本后先更新这些变量，再打 tag。

```powershell
make release-check   # build + vet + test + checkdeps + e2e
make govuln          # govulncheck：0 个可达漏洞
make bench           # 与 docs/perf-baseline.md 对比，退化 >20% 需说明
bash scripts/smoke-linux.sh ./bin/hb   # Linux/CI：真实二进制 --version/probe/doctor/无 TTY 帮助
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-windows.ps1 .\bin\hb.exe  # Windows

# 发布产物 clean-install：下载已发布的 zip、校验 SHA256、解压后跑同一套 smoke
bash scripts/smoke-release.sh v0.4.0 linux_amd64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-release.ps1 -Version v0.4.0 -Platform windows_amd64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-release.ps1 -Version v0.4.0 -Platform windows_arm64

# 真实升级：旧版二进制自己执行 hb upgrade，再验证版本与 .old 残留
bash scripts/smoke-upgrade.sh v0.3.1 v0.4.0 linux_amd64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-upgrade.ps1 -From v0.3.1 -To v0.4.0 -Platform windows_amd64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-upgrade.ps1 -From v0.3.1 -To v0.4.0 -Platform windows_arm64

# Scoop 干净 runner：安装旧版 → 升级 → 卸载（CI 自动跑）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-scoop.ps1 -From v0.3.1 -To v0.4.0
```

## 1. 版本与标签

1. 确认 `docs/CHANGELOG.md` 的 `Unreleased` 已整理到目标版本。
2. 打标签并推送（goreleaser 由标签触发）：

```powershell
git tag -a v0.1.0 -m "v0.1.0"
git push origin v0.1.0
```

## 2. 构建发布产物

本地演练（不发布）：

```powershell
goreleaser release --snapshot --clean
```

已用 snapshot 产物验证过：zip 内二进制名、`checksums.txt` 格式与 `hb upgrade` 的资产匹配逻辑一致。

正式发布：

```powershell
$env:GITHUB_TOKEN = "<有 repo 权限的 token>"
goreleaser release --clean
```

产物（见 `.goreleaser.yaml`）：

- `hb_0.1.0_windows_amd64.zip` / `hb_0.1.0_windows_arm64.zip`
- `hb_0.1.0_linux_amd64.zip`
- `checksums.txt`

## 3. 回填包管理器哈希

从 release 下载 `checksums.txt`，把对应 zip 的 SHA256 填到：

- `winget/manifests/h/HonestBoy/hb/0.1.0/HonestBoy.hb.installer.yaml` 的两处 `InstallerSha256`
- `scoop/hb.json` 的两个 `hash`

替换 `REPLACE_WITH_RELEASE_SHA256` 后校验：

```powershell
winget validate --manifest winget/manifests/h/HonestBoy/hb/0.1.0
scoop checkver .\scoop\hb.json
```

## 4. 验证自更新

```powershell
hb upgrade --check
hb upgrade
hb --version
```

`hb upgrade` 会下载 zip、比对 `checksums.txt` 的 SHA256、替换当前二进制；
Windows 下旧文件先改名为 `hb.exe.old`，下次启动自动清理。

## 4.1 回滚与资产保留

1. release 至少保留最近 2 个版本的可下载资产与 `checksums.txt`；当前保留 `v0.4.0`、`v0.3.1`、`v0.3.0`。
2. 每次发布记录升级前 `hb --version`，升级后跑 `hb --version` / `hb doctor`，并在 `docs/dogfood-log.md` 留痕。
3. 回滚演练：下载上一版 zip → 校验 SHA256 → 关闭 hb → 替换 `%LOCALAPPDATA%\HB\bin\hb.exe`
   （Linux `~/.local/bin/hb`）→ `hb doctor`。若升级刚失败且存在 `hb.exe.old`，可直接改回该文件。
4. 会话 schema 当前为 v1。未来 bump schema 前，发布脚本/流程必须先把 `sessions/*.jsonl` 复制为 `.bak`，
   并在 release notes 写明“降级不兼容”；跨大版本回滚前建议先 `hb export`。
5. 未做代码签名，回滚不能消除 SmartScreen 提示；SHA256 与 release 资产是唯一可信来源。

## 5. 发布后

- 在 `docs/tech-debt.md` 关闭 D05（清单哈希）与 D06（真实升级验证）。
- 提交 winget/scoop 清单（各自仓库 PR）。
- 记录真实升级结果到 `docs/dogfood-log.md`。

## 2026-11-24 v0.1.0 发布演练记录

已通过：

- CI run `45354988179`（commit `5ff1008`）：`build`（Linux `-race`）、`e2e-windows`、`govuln` 全绿。
- ConPTY 真实 TUI：启动、`?` 帮助、`/` 命令面板、`/config`、Ctrl+C 退出。
- 真实模型闭环：临时 Go 仓库修复 `Add`，读取 → 编辑 → test → build → vet → Gate `done`，
  10.8 秒，输入 12425 / 输出 782 tokens，退出码 0。
- `goreleaser release --skip=publish --clean`（本地 tag `v0.1.0`）：
  三个 zip + `checksums.txt`，SHA256 全部匹配，Windows 解压产物 `--version` / `probe` 正常。
- `hb upgrade --api <local>`：下载 `v0.1.0` 资产、校验 SHA256、替换二进制，
  升级后版本为 `0.1.0`。

尚未完成，不能据此直接宣布正式发布：

- ~~`v0.1.0` tag 仅存在本地，尚未 push。~~ 已 push。
- ~~未创建 GitHub Release。~~ 已发布：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.1.0
- ~~winget/scoop 的 SHA256 仍为占位符。~~ 已按真实 checksums 回填；本机无 winget/scoop 命令，安装未实测。
- `hb upgrade --check` 对真实 release 通过；完整 `upgrade` 因本机到 GitHub 资产链路约 19KB/s、2 分钟超时而失败（D13）。
- 本机未跑 `-race`（无 gcc）；CI run `45355568756` 已覆盖并通过。

## 2026-11-24 v0.1.1 发布记录

- 修复 D13：默认 15 分钟、`--timeout`、网络/429/5xx 重试 3 次、TTY 进度。
- `v0.1.1` 已发布：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.1.1
- 线上三个 zip + `checksums.txt` 已核对；winget/scoop 已更新到 0.1.1 并回填真实哈希。
- 用修复后的二进制对真实 GitHub `v0.1.1` 完成下载 → SHA256 → 替换 → 版本确认。
- winget `0.1.0` 与 `0.1.1` 清单已通过 `winget validate`（ManifestVersion 1.6.0，Homepage 改为 PackageUrl）。
- 仍未完成：winget 本地清单安装被本机管理员策略 `LocalManifestFiles` 拦截；scoop 未安装；Linux/arm64 未真机运行。

## 2026-11-25 v0.2.0 发布记录

- 发布提交 `71bedc9`；CI run [45448821770](https://github.com/MC5lan/HonestBoy-CLI/actions/runs/45448821770) 三个 job 全绿。
- tag 与 GitHub Release：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.2.0
- 三个 zip + `checksums.txt` 已上传（state=uploaded）：
  - windows/amd64 `2bb410318249477ac899a27c546900d2805a6e16c3dee27f9e1e7806ac7bdf46`
  - windows/arm64 `7275bca5bf80fe779dc76e472c7e847c693901c56117def531266199aef86f19`
  - linux/amd64 `c8bccc5418175c95aaf5dddac4ffd7238331be46e991225dbf70fd14a17fd5a3`
- winget `0.2.0` 清单与 scoop `hb.json` 已回填真实 SHA256。
- 本机安装：覆盖 `%LOCALAPPDATA%\HB\bin\hb.exe`，旧二进制备份为 `hb.exe.0.1.0-dev.bak`；
  `hb --version` = 0.2.0，`hb probe` 三态通过，`hb upgrade --check` 确认 0.2.0 为最新。
- 说明：goreleaser 在本机下载安装包超时，产物用相同 ldflags 交叉编译 + zip + SHA256 手工构建；
  winget PR 提交与干净 VM 安装/卸载仍未执行。

## 2026-11-25 v0.3.0 发布记录

- 发布提交 `bdf573b`；tag 与 GitHub Release：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.3.0
- 三个 zip + `checksums.txt` 已上传（state=uploaded）：
  - windows/amd64 `7c2c2ae1116aade240881f4c8db8cbe46e9bf6681b5d4cc75f812cd5e6e59d30`
  - windows/arm64 `e0b9d797889040648d62087250efb090cd5b54cd8748776df291786d49bd9126`
  - linux/amd64 `c2e1ff604ec81414a6ca3305aae5e594f080a8e8c0adfb188b7a02ebd4026b50`
- winget `0.3.0` 清单与 scoop `hb.json` 已回填真实 SHA256。
- 本机安装：覆盖 `%LOCALAPPDATA%\HB\bin\hb.exe`，旧 0.2.0 备份为 `hb.exe.0.2.0.bak`。
- 说明：goreleaser 仍未在本机运行；产物用相同 ldflags 手工交叉编译。
- winget 新包 PR 已提交：https://github.com/microsoft/winget-pkgs/pull/488872；
  CLA 已按个人项目签署；校验 01–07（manifest/URL/策略/目录/扫描）通过，
  08 安装验证在 Microsoft 校验队列等待（外部队列，非本地阻塞）。

## 2026-11-25 v0.3.1 发布记录

- 修复：无 TTY 且无配置时 `hb` 不再启动设置向导（会等待 stdin），避免 winget/CI 无参数探测挂起。
- 发布提交 `28321a7`；tag 与 GitHub Release：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.3.1
- 三个 zip + `checksums.txt` 已上传：
  - windows/amd64 `7e30b3d7755da0c68e8abb7e2b88ea8c7286cdb1fd2e4a36c2c58ebdce88f56b`
  - windows/arm64 `ec65a14d69b5116436b4ebdb519303a4b1ccbd5c35a55cddce3b7583ad161fdc`
  - linux/amd64 `92ac5f651ebcd6a91116b29c71f406f8730937791f7c131529bcf79831cf5ef7`
- winget 新包 PR #489065（0.3.1）校验通过：`Validation-Completed` / `Azure-Pipeline-Passed`；
  等待 winget-pkgs moderator 合并。旧 #488872（0.3.0）已关闭。
- 本机安装 0.3.1（旧 0.3.0 备份为 `hb.exe.0.3.0.bak`）；`hb probe` 通过。
- 说明：goreleaser 仍未在本机运行；产物用相同 ldflags 手工交叉编译。

## 2026-11-28 v0.4.0 发布记录

- 体验收口三批：启动接续/doctor/init 测试连接；`hb run` 进度与回执、错误 playbook、`resume <id> --headless`；TUI 异步命令与单卡片工具输出。
- 发布提交 `54f3e25`；tag 与 GitHub Release：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v0.4.0
- 三个 zip + `checksums.txt` 已上传：
  - windows/amd64 `dbb8570709933dbdef390e898337302dea8b4d3b78cbe5251e6ccdeb2de639d2`
  - windows/arm64 `b4f453f08d622ace9f68e5ffb29b870911f48b6f4b5fb48287ac19a1eb0f1d19`
  - linux/amd64 `30b9fbe9b2f31c124b4b0378a0d55bc7146025a4c13b0520eb313ac3423e4515`
- winget/scoop 0.4.0 清单已生成并回填真实 SHA256。外部 winget PR #489065 仍是 0.3.1（已 Validation-Completed，等待 moderator）；0.4.0 的 winget PR 待其合并后再提，避免同包双 PR。
- 本机安装 0.4.0（旧 0.3.1 备份为 `hb.exe.0.3.1.bak`）；`hb probe`、`hb upgrade --check` 通过。
- 说明：goreleaser 仍未在本机运行；产物用相同 ldflags 手工交叉编译。

## 2026-11-29 v1.0.0-rc.1 发布记录（prerelease）

- tag/commit `033106b`；Release：https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v1.0.0-rc.1
- 已标记 **prerelease**，`releases/latest` 仍为 `v0.4.0`；`hb upgrade` 不会把 rc 当稳定版。
- 三个 zip + `checksums.txt` 已上传：
  - windows/amd64 `df358e593980d497a4c0d1c117fc182ea161c1c48e0010bdc7a4ede22414e5d7`
  - windows/arm64 `28daabf5457a17cf45832715336bc6cb852e5dc1b4204cc6f7a90cb424ba9bf5`
  - linux/amd64 `6674e93b5f43a0ed41177ab1b6b9ff59f8d7d79941be54bfc8fdb159c718236c`
- tag CI `46171908360` 重跑后全绿；main CI `46172622071` 已在 Linux/Windows amd64/arm64 下载 rc.1 zip 并跑 clean-install smoke。
- Windows amd64 rc zip 本地 clean-install smoke 通过；本机已覆盖安装 rc.1，旧 0.4.0 备份为 `hb.exe.0.4.0.bak`。
- 已知限制：30 天自用/3 人陌生人按产品决定放弃（未验证）；F06 磁盘满未实测；winget 干净 VM 等 #489065；未签名，采用 SmartScreen 说明 + SHA256；Windows 无 rg 10 万搜索约 25.7s。
- 说明：本次 goreleaser 已在本机实际执行；发布 notes 已补已知限制。

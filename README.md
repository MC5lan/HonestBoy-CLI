# Honest Boy CLI (`hb`)

<p align="center"><a href="README.md">简体中文</a> · <a href="README.en.md">English</a></p>

<p align="center">
  <img src="assets/mascot.png" width="300" alt="Honest Boy 吉祥物">
</p>

<p align="center">
  <a href="https://github.com/MC5lan/HonestBoy-CLI/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/MC5lan/HonestBoy-CLI/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v1.0.0-rc.1"><img alt="Release" src="https://img.shields.io/badge/release-v1.0.0--rc.1-orange"></a>
  <img alt="Go" src="https://img.shields.io/badge/Go-1.27-00ADD8?logo=go&logoColor=white">
  <img alt="License" src="https://img.shields.io/badge/license-Apache--2.0-blue">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Windows%20%7C%20Linux-lightgrey">
</p>

<p align="center"><strong>完成与否，不听模型说了什么，只看验证器跑出了什么。</strong></p>

`hb` 是一个本地 AI 编程智能体 CLI。它在工作区里读写代码、执行命令、跑构建与测试，
但只有 Gate 认可的验证器证据才能把回合标记为 `done`。没有证据的“我修好了”会被拒绝。

> 模型：已修复。
>
> `hb`：`✗ 还不能算完成: 还有改动没验证：README.md` → 退出码 `4`
>
> 模型可以继续跑构建/测试补齐证据，也可以明确弃权。两条路都比假完成诚实。

> **v1.0.0-rc.1 是技术候选版，不是最终 v1.0.0。**
> 30 天连续真实自用与 3 人陌生人测试按产品决定放弃执行，未验证；F06 真实磁盘满、winget 干净 VM
> 仍未完成。完整边界见 [release notes](https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v1.0.0-rc.1)
> 与 [frozen-scope](docs/frozen-scope.md)。这些项目没有被写成“通过”。

## 适合谁

- 适合：想要**可审计完成结论**、本地运行、终端工作流的开发者。
- 适合：愿意给模型配置自己的端点与密钥，接受“没有验证证据就不算完成”。
- 不适合：需要 GUI/编辑器插件、云端沙箱、账号体系或绝对防作弊的场景。
- 不适合：完全不想配置模型端点/密钥的人。

## 亮点

| 能力 | 说明 |
|---|---|
| **证据门禁** | `done` 必须由本次真实运行、通过、可接地的 `build` / `test` / `vet` 证据支撑 |
| **可审计** | 证据带原文哈希，Receipt 串成哈希链；`hb verify` 定位篡改 |
| **真工具** | 读/写/精确编辑、`apply_patch`、搜索、shell、构建/测试/静态检查 |
| **长任务** | 上下文压缩、仓库地图、每轮检查点、`hb rewind` 代码回退；SSE 断流自动续写、`hb resume --last` 会话级续跑 |
| **工作流** | 计划模式 + `hb approve`、`--auto-commit`、`hb undo` / `hb diff` |
| **质量契约** | 常开；要求完整实现、边界/安全、最小 diff，并检查 TODO/FIXME/占位符 |
| **TUI** | 简洁标题栏、可滚动对话、右侧可观测面板、`/` 命令面板、`?` 帮助页 |
| **模型** | OpenAI Chat、Anthropic Messages、OpenAI Responses 三套协议 |
| **本地** | 会话只落本机，无遥测；密钥只从环境变量读取 |

## 快速开始

先按下方[安装](#安装)把 `hb` 放进 PATH，然后：

```bash
hb doctor                          # 环境自检：配置/密钥/端点/工作区/终端
hb init                            # 首次配置：端点、模型、密钥环境变量名
hb probe                           # 无需密钥：先验证 Gate 拦不拦得住虚报
hb run "修复 go test ./... 的失败"   # 单次任务
hb                                 # TUI（需要 TTY）
```

## 工作方式

```text
模型 ──▶ 工具 ──▶ 沙箱 ──▶ 验证器证据 ──▶ Gate ──▶ done
                                        │
                     缺证据 / 失败 / 覆盖不到 └──▶ 拒绝（退出码 4）
```

- 只有 `Provenance=observed`、`Ran=true`、一级验证器、`ExitCode>=0`、`OK=true`、原文哈希匹配，证据才能接地。
- 验证器没运行属于“证据缺失”，不冒充成功，也不冒充失败。
- Gate 是唯一能写 `done` 的组件；状态机里没有“动作 → done”的边。

机制细节见 [`docs/architecture.md`](docs/architecture.md) 与 [`docs/evidence-format.md`](docs/evidence-format.md)。

## 常用命令

| 命令 | 说明 |
|---|---|
| `hb` / `hb chat` | 启动 TUI（需要 TTY） |
| `hb run <prompt>` | 单次执行；`--plan` 先出计划，`--diff` 注入工作区 diff，`--profile` 输出耗时，`--auto-commit` 自动提交，`--auto-resume` 无任务时续跑未完成会话 |
| `hb probe` | 三态探针，离线验证 Gate |
| `hb verify` / `hb stats` | 校验证据链 / 诚实度统计 |
| `hb sessions` / `hb resume <id>` | 会话列表 / 恢复 |
| `hb resume --last` | 续跑当前工作区最近一条未完成会话（崩溃/超时/网络中断），已完成的工具不重放 |
| `hb resume <id> --headless` | 非交互续跑指定未完成会话，适合脚本/CI |
| `hb approve <id>` | 批准计划并执行 |
| `hb init` / `hb doctor` / `hb config` | 初始化 / 环境自检 / 配置 |
| `hb upgrade` / `hb gc` / `hb export` | 自更新 / 清理 / 脱敏导出 |

完整参数与 TUI 快捷键见 [`docs/commands.md`](docs/commands.md)。

## TUI

- **顶部**：固定 3 行简洁标题栏（品牌 / 模型 / 工作区），空间留给对话区。
- **中部**：流式 Markdown、代码高亮、工具卡片与可展开的 diff；支持 PgUp/PgDn、Ctrl+U/D 和滚轮回看历史。
- **右侧**：可观测面板（本轮/会话的工具成败、Gate 规则、上下文估算）。
- **底部**：审批卡片、忙碌行、命令面板、多行输入框与状态栏。
- **主题**：`theme=auto|dark|light`。`light` 只适合浅色终端；深色终端请用 `dark`。
  主题与终端背景相反时，启动会临时纠正并提示 `/theme` 保存正确值。
- **多轮**：同一会话自动续接上下文；`/sessions` 可选择恢复，`/new` 开始新会话。
- **队列**：回合进行中提交的任务排队，结束后自动发送；`Esc` 中断并清空队列。

| 快捷键 | 行为 |
|---|---|
| `Enter` | 提交任务；命令面板中执行高亮项 |
| `Shift+Enter / Alt+Enter` | 输入换行 |
| `Ctrl+C` | 中断当前回合；空闲时连按两次退出 |
| `Ctrl+L` | 清屏 |
| `Ctrl+O` | 展开/折叠工具输出 |
| `Ctrl+R` | 只读重放当前会话 |
| `Ctrl+Home / Ctrl+End` | 对话区到顶/到底 |
| `Ctrl+U / Ctrl+D` | 对话区上/下半页 |
| `PgUp / PgDn` | 对话区翻页（滚轮同效） |
| `Esc` | 中断并清空队列 / 关闭提示 |
| `↑ / ↓` | 历史输入 / 命令面板选择 |
| `Tab` | 补全命令 |
| `?` | 快捷键帮助 |
| `/` | 命令面板 |

## 配置速查

配置文件：Windows `%LOCALAPPDATA%\HB\config.json`，Linux `~/.config/HB/config.json`。

| 键 | 默认 | 说明 |
|---|---|---|
| `workdir` | 当前目录 | 默认工作区（沙箱边界）；`--cwd` 可临时覆盖 |
| `theme` | `auto` | `auto` / `dark` / `light`；深色终端用 `dark` |
| `context.window` | `960k` | 上下文窗口：`300k` / `600k` / `960k` |
| `reasoning_effort` | 提供方默认 | 思考强度：`low` / `high` / `max` |
| `max_output_tokens` | `auto` | 单次输出预算；`auto` 时 max 思考为 128k、其余 64k |
| `rigor` | `strict（常开）` | 质量契约与占位符检查不能关闭；旧值 `normal` 自动收敛为 strict |
| `approval.write` / `.exec` | `auto` / `ask` | 写文件 / 执行命令的审批策略 |
| `tools.custom_dir` | 空 | 自定义工具目录，如 `tools.d`；默认关闭 |
| `web.enabled` / `web.allowed_domains` | `false` / 空 | 受限网页读取；开启必须配域名白名单 |

```bash
hb config set workdir D:\code\your-project
hb config set theme dark
hb config set context.window 600k
hb config set reasoning_effort low
hb config set approval.write ask
```

## 安装

### 方式 A：下载 release（推荐）

1. 从 [Releases](https://github.com/MC5lan/HonestBoy-CLI/releases) 下载对应平台的 zip。
   当前 `v1.0.0-rc.1` 是 prerelease，稳定版为 `v0.4.0`。
2. Windows 解压到 `%LOCALAPPDATA%\HB\bin`，把该目录加入用户 `PATH`，新开终端。
   Linux 解压到 `~/.local/bin`，确保该目录在 `PATH`：

```bash
mkdir -p ~/.local/bin
unzip hb_1.0.0-rc.1_linux_amd64.zip -d ~/.local/bin
chmod +x ~/.local/bin/hb
```

3. 校验 SHA256，详见下方[校验与回滚](#校验与回滚)。
4. 第一次运行：

```powershell
hb doctor      # 检查配置、密钥变量、端点、工作区
hb init        # 配置端点/模型/密钥变量；可顺便测试连接
hb probe       # 离线验证 Gate 三态
```

大仓库建议安装 ripgrep：Windows `winget install BurntSushi.ripgrep.MSVC`，
Linux `apt install ripgrep`。没有也能搜索，但 10 万文件级会明显变慢；`hb doctor` 会提示。

> `hb upgrade` 只跟随稳定版 latest；rc.1 不会自动升级上来，需手动下载。
> 未做代码签名，SmartScreen 可能提示“Windows 已保护你的电脑”；选择“更多信息 → 仍要运行”。
> SHA256 见 release 的 `checksums.txt`。

### 方式 B：winget（等清单合并后）

```powershell
winget install --id HonestBoy.hb -e
```

当前外部 PR 仍是 0.3.1：https://github.com/microsoft/winget-pkgs/pull/489065
rc.1 未提交 winget；等该 PR 合并后再补稳定版清单。

### 方式 C：从源码（开发/贡献）

Windows：

```powershell
git clone https://github.com/MC5lan/HonestBoy-CLI.git
cd HonestBoy-CLI
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

Linux：

```bash
git clone https://github.com/MC5lan/HonestBoy-CLI.git
cd HonestBoy-CLI
go build -o bin/hb ./cmd/hb
install -m 755 bin/hb ~/.local/bin/hb   # 确保 ~/.local/bin 在 PATH
```

从源码构建需要 Go 1.27+。`winget/` 与 `scoop/` 是发布清单的暂存目录；
Scoop 已在干净 runner 验证安装/升级/卸载，但尚未上架官方 bucket。

## 校验与回滚

每个 release 都附带 `checksums.txt`。下载 zip 后先校验，再解压：

```powershell
# Windows
Get-FileHash .\hb_1.0.0-rc.1_windows_amd64.zip -Algorithm SHA256
Select-String .\checksums.txt -Pattern 'windows_amd64'
```

```bash
# Linux（checksums.txt 可能由 Windows 生成，先去掉 CR）
tr -d '\r' < checksums.txt | sha256sum -c - --ignore-missing
```

`hb upgrade` 会自动比对 release 的 SHA256；校验失败不会替换当前二进制。

回滚步骤（当前会话 schema 为 v1，`1.0.0-rc.1`/`0.4.x` 可回滚到稳定版）：

1. 关闭所有 `hb` 进程，记录 `hb --version`。
2. 从 [Releases](https://github.com/MC5lan/HonestBoy-CLI/releases) 下载上一版 zip，按上面的方法校验 SHA256。
3. 解压出 `hb.exe`，替换 `%LOCALAPPDATA%\HB\bin\hb.exe`；Linux 替换 `~/.local/bin/hb`。
4. 如果升级过程中留下 `hb.exe.old`，也可以直接用它恢复：
   ```powershell
   Move-Item "$env:LOCALAPPDATA\HB\bin\hb.exe.old" "$env:LOCALAPPDATA\HB\bin\hb.exe" -Force
   ```
5. 运行 `hb doctor` 和 `hb --version` 确认。

稳定版建议保留最近 2 个版本（当前 `v0.4.0`、`v0.3.1`）；rc.1 是预发布，可保留供测试。
跨大版本回滚前，先备份 `%LOCALAPPDATA%\HB\sessions`（Linux `~/.config/HB/sessions`）或运行 `hb export`；
会话文件格式升级前，发布流程要求先复制 `.jsonl` 为 `.bak`，并在 release notes 标明是否可逆。

## 质量与验证

- CI 每次 push 运行：`go test ./... -race`、真实二进制 e2e、`golangci-lint`、`staticcheck`、`deadcode`、`govulncheck`。
- 三平台真实二进制 smoke：Linux amd64、Windows amd64、Windows arm64。
- release 产物 clean-install smoke：下载已发布 zip、校验 SHA256、解压后跑 `--version`/`probe`/`doctor`。
- v0.3.1 → v0.4.0 真实升级 smoke，以及干净 runner 上的 Scoop 安装/升级/卸载。
- 10 万文件搜索基线、失败场景和已知限制见 [`docs/perf-baseline.md`](docs/perf-baseline.md)、
  [`docs/failure-scenarios.md`](docs/failure-scenarios.md)、[`docs/tech-debt.md`](docs/tech-debt.md)。

## 文档

- [架构与机制](docs/architecture.md)
- [命令与快捷键](docs/commands.md)
- [证据格式](docs/evidence-format.md)
- [严格质量契约](docs/rigor.md)
- [自定义工具与 web_fetch](docs/custom-tools.md)
- [故障排查](docs/troubleshooting.md)
- [性能基线](docs/perf-baseline.md)
- [失败场景与极端输入](docs/failure-scenarios.md)
- [能力边界](docs/frozen-scope.md)
- [变更记录](docs/CHANGELOG.md)
- [发布清单](docs/release-checklist.md)
- [30 天自用模板](docs/dogfood-template.md) / [陌生人测试脚本](docs/stranger-test.md)
- [设计论文（PDF）](docs/paper/constructive-closure.pdf)

## 开发

```bash
go test ./...        # 单测 + 回放 + 模糊种子
make e2e             # 真实二进制 + HTTP 模型桩
make release-check   # build + vet + test + checkdeps + e2e
bash scripts/smoke-linux.sh ./bin/hb   # Linux/CI 真实二进制 smoke
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-windows.ps1 .\bin\hb.exe  # Windows
```

判定逻辑只放在 `internal/core`（纯函数、仅标准库），UI 不写判定；
依赖方向由 `scripts/checkdeps.*` 机器化检查。贡献约定见 [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md)。

## 状态

核心机制、三套协议、TUI、证据链、检查点、计划模式、常开质量契约与发布脚手架均已实现。
`v1.0.0-rc.1` 是技术候选版；30 天真实自用与 3 人陌生人测试按产品决定放弃，未验证，
不构成最终 v1.0.0 的完整验收。发布门与已知限制见
[`docs/roadmap-v1.0.md`](docs/roadmap-v1.0.md) 与 [`docs/frozen-scope.md`](docs/frozen-scope.md)。

Apache-2.0，见 [`LICENSE`](LICENSE)。

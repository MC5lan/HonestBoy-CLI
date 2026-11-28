# Honest Boy CLI (`hb`)

<p align="center"><a href="README.md">简体中文</a> · <a href="README.en.md">English</a></p>

<p align="center">
  <img src="assets/mascot.png" width="300" alt="Honest Boy mascot">
</p>

<p align="center">
  <a href="https://github.com/MC5lan/HonestBoy-CLI/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/MC5lan/HonestBoy-CLI/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v1.0.0-rc.1"><img alt="Release" src="https://img.shields.io/badge/release-v1.0.0--rc.1-orange"></a>
  <img alt="Go" src="https://img.shields.io/badge/Go-1.27-00ADD8?logo=go&amp;logoColor=white">
  <img alt="License" src="https://img.shields.io/badge/license-Apache--2.0-blue">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Windows%20%7C%20Linux-lightgrey">
</p>

<p align="center"><strong>Completion is not what the model says. It is what the verifier actually produced.</strong></p>

`hb` is a local AI coding-agent CLI. It reads and writes code, runs commands, builds, and tests inside
your workspace, but a turn can be marked `done` only when Gate accepts verifier evidence. An unsupported
"fixed it" claim is rejected.

> Model: Fixed.
>
> `hb`: `✗ cannot mark done: unverified changes: README.md` → exit code `4`
>
> The model can run the missing build/tests, or explicitly abstain. Both are more honest than a false "done".

> **v1.0.0-rc.1 is a technical release candidate, not the final v1.0.0.**
> The 30-day self-dogfood and 3-person stranger test were explicitly waived by the product owner and
> remain unverified. F06 (real disk-full) and the clean-VM winget flow are still open. See the
> [release notes](https://github.com/MC5lan/HonestBoy-CLI/releases/tag/v1.0.0-rc.1) and
> [frozen-scope](docs/frozen-scope.md). None of these are presented as passed.

## Who it is for

- Developers who want an **auditable completion decision**, local execution, and a terminal workflow.
- Users who can provide their own model endpoint and API key, and accept "no evidence, no `done`".
- It is not for GUI/editor-plugin users, cloud-sandbox users, account-based services, or people who
  need absolute anti-cheat guarantees.
- It is not for users who do not want to configure a model endpoint/key.

## Highlights

| Capability | What it does |
|---|---|
| **Evidence gate** | `done` requires build/test/vet evidence that actually ran, passed, and is grounded in this turn |
| **Auditable** | Evidence carries raw-output hashes; receipts form a hash chain; `hb verify` catches tampering |
| **Real tools** | Read/write, exact edits, `apply_patch`, search, shell, build/test/static checks |
| **Long tasks** | Context compaction, repo map, per-turn checkpoints, `hb rewind`; SSE resume and `hb resume --last` |
| **Workflow** | Plan mode + `hb approve`, `--auto-commit`, `hb undo` / `hb diff` |
| **Quality contract** | Always on: complete implementation, edge cases/security, minimal diff, TODO/FIXME/placeholder checks |
| **TUI** | Compact header, scrollback, live observability panel, `/` command palette, `?` help |
| **Models** | OpenAI Chat, Anthropic Messages, OpenAI Responses |
| **Local** | Sessions stay on your machine; no telemetry; keys come from environment variables |

## Quick start

Install `hb` first (see [Install](#install)), then:

```bash
hb doctor                          # config, key env, endpoint, workspace, terminal
hb init                            # endpoint, model, API-key environment name
hb probe                           # offline Gate probe; no API key needed
hb run "fix the failing go test ./..."
hb                                 # TUI (requires a TTY)
```

## How it works

```text
model ──▶ tools ──▶ sandbox ──▶ verifier evidence ──▶ Gate ──▶ done
                                           │
                 missing / failed / irrelevant evidence └──▶ reject (exit 4)
```

- Evidence is grounded only with `Provenance=observed`, `Ran=true`, a primary verifier, `ExitCode>=0`,
  `OK=true`, and a matching raw-output hash.
- A verifier that did not run is "missing evidence", not success and not failure.
- Gate is the only component that can write `done`; the state machine has no "action → done" edge.

See [`docs/architecture.md`](docs/architecture.md) and [`docs/evidence-format.md`](docs/evidence-format.md).

## Common commands

| Command | Purpose |
|---|---|
| `hb` / `hb chat` | Start the TUI (requires a TTY) |
| `hb run <prompt>` | One-shot run; `--plan`, `--diff`, `--profile`, `--auto-commit`, `--auto-resume` |
| `hb probe` | Offline three-state Gate probe |
| `hb verify` / `hb stats` | Verify the receipt chain / honesty statistics |
| `hb sessions` / `hb resume <id>` | List sessions / resume one |
| `hb resume --last` | Resume the latest unfinished session in this workspace; completed tools are not replayed |
| `hb resume <id> --headless` | Non-interactive resume for scripts/CI |
| `hb approve <id>` | Approve a plan and execute it |
| `hb init` / `hb doctor` / `hb config` | Initialize / diagnose / configure |
| `hb upgrade` / `hb gc` / `hb export` | Self-update / cleanup / redacted export |

See [`docs/commands.md`](docs/commands.md) for all flags and TUI keys.

## TUI

- **Header:** fixed three-line brand/model/workspace strip.
- **Conversation:** streaming Markdown, code highlighting, tool cards, expandable diffs; PgUp/PgDn,
  Ctrl+U/D, and the mouse wheel scroll history.
- **Right panel:** live tool/Gate/context observability.
- **Bottom:** approval cards, busy line, command palette, multiline composer, status bar.
- **Theme:** `auto|dark|light`. `light` is only for light terminals; use `dark` on a dark terminal.
  If the configured theme conflicts with the detected background, startup temporarily corrects it and
  suggests `/theme` to save the right value.
- **Sessions:** multi-turn context is automatic; `/sessions` resumes; `/new` starts fresh.
- **Queue:** prompts submitted while a turn is running are queued and sent when it ends; `Esc` interrupts
  and clears the queue.

| Key | Action |
|---|---|
| `Enter` | Submit / execute the highlighted palette item |
| `Shift+Enter / Alt+Enter` | Insert newline |
| `Ctrl+C` | Interrupt the turn; press twice when idle to exit |
| `Ctrl+L` | Clear screen |
| `Ctrl+O` | Expand/collapse tool output |
| `Ctrl+R` | Read-only replay of the current session |
| `Ctrl+Home / Ctrl+End` | Top / bottom of conversation |
| `Ctrl+U / Ctrl+D` | Half-page up / down |
| `PgUp / PgDn` | Page up / down (mouse wheel works too) |
| `Esc` | Interrupt and clear queue / close hint |
| `↑ / ↓` | Input history / palette selection |
| `Tab` | Complete command |
| `?` | Key help |
| `/` | Command palette |

## Configuration

Config file: Windows `%LOCALAPPDATA%\HB\config.json`, Linux `~/.config/HB/config.json`.

| Key | Default | Meaning |
|---|---|---|
| `workdir` | cwd | Sandbox root; `--cwd` overrides for one run |
| `theme` | `auto` | `auto` / `dark` / `light`; use `dark` on dark terminals |
| `context.window` | `960k` | Context window: `300k` / `600k` / `960k` |
| `reasoning_effort` | provider default | `low` / `high` / `max` |
| `max_output_tokens` | `auto` | Output budget; `auto` gives 128k for max reasoning, 64k otherwise |
| `rigor` | `strict` (always on) | Quality contract/placeholder checks cannot be disabled; legacy `normal` converges to strict |
| `approval.write` / `.exec` | `auto` / `ask` | Write / command approval policy |
| `tools.custom_dir` | empty | Custom tool directory such as `tools.d`; disabled by default |
| `web.enabled` / `web.allowed_domains` | `false` / empty | Restricted web fetch; enabling it requires a domain allowlist |

```bash
hb config set workdir D:\code\your-project
hb config set theme dark
hb config set context.window 600k
hb config set reasoning_effort low
hb config set approval.write ask
```

## Install

### Option A: download a release (recommended)

1. Download the zip for your platform from [Releases](https://github.com/MC5lan/HonestBoy-CLI/releases).
   `v1.0.0-rc.1` is a prerelease; the current stable release is `v0.4.0`.
2. On Windows, extract to `%LOCALAPPDATA%\HB\bin`, add that directory to your user `PATH`, and open a
   new terminal. On Linux, extract to `~/.local/bin` and make sure it is on `PATH`:

```bash
mkdir -p ~/.local/bin
unzip hb_1.0.0-rc.1_linux_amd64.zip -d ~/.local/bin
chmod +x ~/.local/bin/hb
```

3. Verify SHA256; see [Verify and roll back](#verify-and-roll-back).
4. First run:

```powershell
hb doctor      # config, key env, endpoint, workspace
hb init        # endpoint/model/key env; optional live connection test
hb probe       # offline three-state Gate probe
```

For large repositories, install ripgrep: Windows `winget install BurntSushi.ripgrep.MSVC`,
Linux `apt install ripgrep`. Search still works without it, but 100k-file scans are much slower;
`hb doctor` will warn.

> `hb upgrade` follows the stable `latest` release only; rc.1 will not auto-upgrade onto your machine.
> There is no code signing, so SmartScreen may show “Windows protected your PC”; choose
> “More info → Run anyway”. SHA256 is in the release `checksums.txt`.

### Option B: winget (after the manifest is merged)

```powershell
winget install --id HonestBoy.hb -e
```

The external PR is still 0.3.1: https://github.com/microsoft/winget-pkgs/pull/489065
rc.1 is not submitted to winget; a stable manifest will follow after the current PR merges.

### Option C: build from source

Windows:

```powershell
git clone https://github.com/MC5lan/HonestBoy-CLI.git
cd HonestBoy-CLI
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

Linux:

```bash
git clone https://github.com/MC5lan/HonestBoy-CLI.git
cd HonestBoy-CLI
go build -o bin/hb ./cmd/hb
install -m 755 bin/hb ~/.local/bin/hb   # make sure ~/.local/bin is on PATH
```

Go 1.27+ is required to build from source. `winget/` and `scoop/` are staging directories for release
manifests. Scoop installation/upgrade/uninstall has been verified on a clean runner but is not yet in
the official Scoop bucket.

## Verify and roll back

Every release includes `checksums.txt`. Verify the zip before extracting:

```powershell
# Windows
Get-FileHash .\hb_1.0.0-rc.1_windows_amd64.zip -Algorithm SHA256
Select-String .\checksums.txt -Pattern 'windows_amd64'
```

```bash
# Linux (checksums.txt may be generated on Windows; strip CR first)
tr -d '\r' < checksums.txt | sha256sum -c - --ignore-missing
```

`hb upgrade` verifies the release SHA256 and refuses to replace the binary on a mismatch.

Rollback (current session schema is v1; rc.1/0.4.x can roll back to a stable release):

1. Close all `hb` processes and record `hb --version`.
2. Download the previous release zip from [Releases](https://github.com/MC5lan/HonestBoy-CLI/releases)
   and verify its SHA256.
3. Extract `hb.exe` and replace `%LOCALAPPDATA%\HB\bin\hb.exe`; on Linux replace `~/.local/bin/hb`.
4. If an upgrade left `hb.exe.old`, you can restore it directly:
   ```powershell
   Move-Item "$env:LOCALAPPDATA\HB\bin\hb.exe.old" "$env:LOCALAPPDATA\HB\bin\hb.exe" -Force
   ```
5. Run `hb doctor` and `hb --version` to confirm.

Keep the last two stable releases available (`v0.4.0`, `v0.3.1`); rc.1 is a prerelease and can be kept
for testing. Before a cross-major rollback, back up `%LOCALAPPDATA%\HB\sessions`
(Linux `~/.config/HB/sessions`) or run `hb export`. Before a future session-format upgrade, the release
process must copy `.jsonl` files to `.bak` and state in the release notes whether the upgrade is reversible.

## Quality and verification

- Every push runs `go test ./... -race`, real-binary e2e, `golangci-lint`, `staticcheck`, `deadcode`,
  and `govulncheck`.
- Real-binary smoke on Linux amd64, Windows amd64, and Windows arm64.
- Published-release clean-install smoke: download zip, verify SHA256, unpack, run `--version`/`probe`/`doctor`.
- Real v0.3.1 → v0.4.0 upgrade smoke, plus Scoop install/upgrade/uninstall on a clean runner.
- 100k-file search baseline, failure scenarios, and known limits:
  [`docs/perf-baseline.md`](docs/perf-baseline.md), [`docs/failure-scenarios.md`](docs/failure-scenarios.md),
  and [`docs/tech-debt.md`](docs/tech-debt.md).

## Documentation

- [Architecture](docs/architecture.md)
- [Commands and TUI keys](docs/commands.md)
- [Evidence format](docs/evidence-format.md)
- [Strict quality contract](docs/rigor.md)
- [Custom tools and web_fetch](docs/custom-tools.md)
- [Troubleshooting](docs/troubleshooting.md)
- [Performance baseline](docs/perf-baseline.md)
- [Failure scenarios and extreme inputs](docs/failure-scenarios.md)
- [Scope and non-goals](docs/frozen-scope.md)
- [Changelog](docs/CHANGELOG.md)
- [Release checklist](docs/release-checklist.md)
- [30-day dogfood template](docs/dogfood-template.md) / [stranger-test script](docs/stranger-test.md)
- [Design paper (PDF)](docs/paper/constructive-closure.pdf)

## Development

```bash
go test ./...        # unit + replay + fuzz seeds
make e2e             # real binary + HTTP model stub
make release-check   # build + vet + test + checkdeps + e2e
bash scripts/smoke-linux.sh ./bin/hb   # Linux/CI real-binary smoke
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/smoke-windows.ps1 .\bin\hb.exe  # Windows
```

Decision logic lives only in `internal/core` (pure functions, standard library only); the UI does not
implement decisions. Dependency direction is checked by `scripts/checkdeps.*`. Contribution rules are
in [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md).

## Status

Core mechanisms, three protocols, TUI, evidence chain, checkpoints, plan mode, the always-on quality
contract, and release scaffolding are implemented. `v1.0.0-rc.1` is a technical release candidate;
the 30-day self-dogfood and 3-person stranger test were waived by the product owner and remain
unverified, so they are not part of a complete final v1.0.0 acceptance. See
[`docs/roadmap-v1.0.md`](docs/roadmap-v1.0.md) and [`docs/frozen-scope.md`](docs/frozen-scope.md).

Apache-2.0, see [`LICENSE`](LICENSE).

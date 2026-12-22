# Zeta

[![CI](https://github.com/Bindles/zeta/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Bindles/zeta/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Bindles/zeta?label=release)](https://github.com/Bindles/zeta/releases/latest)

**The futuristic shell layer for PowerShell — v2.1.2 "NOVA".**

[Website](https://bindles.github.io/zeta/) · [Roadmap](ROADMAP.md) · [Releases](https://github.com/Bindles/zeta/releases) · [Changelog](CHANGELOG.md) · [Blog](docs/BLOG.md)

Zeta is a themeable, plugin-driven prompt and shell framework for Windows PowerShell 5.1 and
PowerShell 7. It keeps every PowerShell semantic intact — every cmdlet, module, and .NET type
still works — and adds a deep-space prompt, terminal protocols, a live command deck, plugins,
a Rust sensor, Git Bash handoff, and a colour studio on top.

```text
╭─ ▸ ~/dev/zeta  ◆ feat/nova ↑1 +2 ~1 ?3                          14:03
╰─❯ zeta dash
```

![Zeta prompt — zeta and tokyo-night](docs/preview.png)

<sub>The preview image shows the classic two-line layout. NOVA renders the directory pill with a
truecolour gradient; run `zeta dash` or launch a fresh shell to see it in your terminal.</sub>

---

## Install

**One line — any Windows machine, no admin, no clone:**

```powershell
irm https://github.com/Bindles/zeta/releases/latest/download/install.ps1 | iex
```

The bootstrap script downloads the latest release bundle, checks its SHA256 against
`Zeta.sha256`, extracts it to a temp folder, and runs the installer.

**From a checkout:**

```powershell
git clone https://github.com/Bindles/zeta
cd zeta
.\install.ps1
.\install.ps1 -Theme tokyo-night    # or choose a theme during install
```

Then restart the shell, or load it now:

```powershell
. $PROFILE
```

Every release also ships **`Zeta.zip`**, **`Zeta-<version>.zip`**, **`Zeta.<version>.nupkg`**
(for PowerShell Gallery / PSResourceGet feeds), **`Zeta.sha256`** and **`install.ps1`** on the
[GitHub Releases page](https://github.com/Bindles/zeta/releases). No PSGallery key? Use the
one-line installer or the zip.

The installer is idempotent: it copies the module to your user module path for both PowerShell
editions, builds the Rust sensor when `cargo` is available, adds a marker block to your
PowerShell profile, and hooks `~/.bashrc` so Git Bash gets the themed prompt too. No admin
rights, no system-wide changes. Opt out with `-NoProfile` / `-NoBashProfile` / `-SkipBuild`.

Installed from a feed or a `.nupkg` instead? Run:

```powershell
Import-Module Zeta
Install-ZetaProfile      # marker block in $PROFILE.CurrentUserAllHosts
Initialize-Zeta
```

**Requirements:** PowerShell 5.1+ (7.x recommended). Optional: `cargo` for the native sensor
(everything works without it), a Nerd Font for powerline glyphs (falls back automatically).

## What NOVA adds

| Feature | What it does |
|---|---|
| **`nova` theme (new default)** | Deep-space palette, gradient directory pill (ion cyan → violet → plasma magenta), git pill, `duration`, `battery`, `date` and `clock`. 8 themes total, including the light `polar` theme. |
| **2.1.0 polish** | Light `polar` theme; every shipped theme paints the directory pill with a palette gradient; gradient rule and sparkline in `zeta dash` and the banner; palette swatches in `zeta theme preview`; the Windows Terminal scheme name and font size come from the theme and config. |
| **2.1.1 faster Bash gradients** | Compact xterm lookup tables make 256/16-colour Bash quantisation constant-time, and rendered gradient pills are cached across prompts. |
| **2.1.2 accessible palettes** | Low-contrast `muted`/`err` entries were raised in `tokyo-night`, `nord`, `gruvbox-dark` and `catppuccin-mocha`, so all 8 shipped themes pass all 27 WCAG AA checks. |
| **Gradient renderer** | Multi-stop foreground gradients and per-character background gradients in truecolor, with 256/16-colour quantisation. |
| **Shell integration** | OSC 133 `A`/`B`/`C`/`D` semantic prompt marks, OSC 7 + OSC 9;9 cwd reporting, OSC 9;4 tab/taskbar progress (spinner while a command runs, clear on the next prompt), OSC 8 clickable directory link, and OSC 777 desktop notification for commands longer than 10 s. |
| **CTA-2048 prompt marks** | The Windows Terminal fragment now sets `autoMarkPrompts` and `showMarksOnScrollbar`, so shell integration marks show in the scrollbar. |
| **`zeta dash`** | Orbital command deck: host, shell, git, languages, sensor, worker, plugins, feature flags, and a live latency sparkline. `zeta dash watch` refreshes it in place; `-Json` and `-Plain` for scripts. |
| **`zeta nova`** | One command to switch to the NOVA theme, enable shell integration, notifications, hyperlinks and the banner, and install the Windows Terminal profile. |
| **NOVA banner** | Compact gradient startup banner in interactive Windows Terminal sessions. Disable with `features.banner = false` or `ZETA_NO_BANNER=1`. |
| **Packaging + releases** | `package.ps1` builds the zip, Gallery `.nupkg`, staging tree, checksums and bootstrap installer. Tagging `v*` runs the release workflow. |

All terminal sequences are optional: a terminal that does not understand a sequence ignores it,
and every feature can be turned off in `config.json` or with `ZETA_SHELL_INTEGRATION=0`.
Gradient pills render per character in both PowerShell and Git Bash, in truecolor, 256-colour
and 16-colour modes. The Bash quantiser uses exported lookup tables (constant time per
character) and caches rendered pills.

### Old version snapshot

The complete 1.1.0 version is saved as annotated tag **`v1.1.0`** and branch
**`snapshot/v1.1.0`** (commit `a29358d`), and `git clone --branch v1.1.0` still installs the old
prompt polish release. A copy of the local 1.1.0 config, compiled bash theme and prompt is kept
in `%LOCALAPPDATA%\Zeta\snapshots\v1.1.0\`.

## Daily use

```powershell
zeta dash                        # orbital command deck (HUD)
zeta dash watch                  # live refreshing dashboard
zeta dash json                   # machine-readable telemetry
zeta nova                        # apply the flagship NOVA mode and profile
zeta banner                      # print the NOVA banner
zeta theme list                  # 8 shipped themes
zeta theme preview polar         # surfaces, palette swatches + WCAG AA contrast report
zeta theme set tokyo-night       # persists to config.json
zeta theme next                  # next theme (zeta theme prev goes back)
zeta config get prompt.duration  # read one setting
zeta config set prompt.duration false
zeta segments                    # list the 20 segments and what they show
zeta plugin list                 # what is loaded, what it requires
zeta plugin add docker
zeta completion menu             # Tab -> dropdown; Shift+Tab -> inline cycling
zeta doctor                      # capability matrix + performance + fixes
zeta bench                       # prompt latency percentiles
zeta update                      # git pull + reinstall (refuses on a dirty tree)
```

## What you get

| | |
|---|---|
| **8 themes** | `nova` (default), `polar` (light), `zeta`, `tokyo-night`, `catppuccin-mocha`, `nord`, `gruvbox-dark`, `synthwave` |
| **20 segments** | dir, git, langs, duration, clock, exit status, kube, aws, docker, venv, battery, jobs, elevated, history, host, date… |
| **10 plugins** | core (`take`, `up`, `extract`), git, z, history, docker, dotnet, python, clip, dirhistory, fetch |
| **`z` jump** | frecency index: `z part-of-path`, `z -l`, `z -` — **same index in PowerShell and bash** |
| **Windows Terminal** | a real profile fragment with a matching colour scheme (named by the theme), the configured font size, prompt marks and scrollbar marks |
| **Glyph fallback** | nerd → unicode → ascii, auto-detected, so no boxes on a fresh Windows install; the ASCII tier is plain text with no `+-` box art |
| **Polished defaults** | Windows Terminal switches to UTF-8 automatically (5.1 keeps `╭─ ❯`); home shows a single `~`; git colour follows state; timing starts at 500 ms |
| **Theme & config tools** | `zeta theme next/prev`, `zeta config get/set`, `zeta segments`, and Tab completion for `zeta` commands, themes, plugins, shells and new NOVA actions in PowerShell and Git Bash |

### Terminal protocols

| Protocol | Sequence | Used for |
|---|---|---|
| Semantic prompt | `OSC 133;A` / `B` / `C` / `D;<exit>` | Prompt start, command start, output start, exit status |
| Working directory | `OSC 7` + `OSC 9;9` | New tabs/splits open in the current folder |
| Taskbar progress | `OSC 9;4;3` / `OSC 9;4;0` | Indeterminate spinner while a command runs, cleared on the next prompt |
| Hyperlink | `OSC 8` | Ctrl+click the directory pill to open the folder |
| Notification | `OSC 777;notify` | Desktop notification when a command runs longer than `prompt.notifyThresholdMs` (default 10000) |

### Completion style

Tab completes either way - what changes is *how*:

| Mode | Tab does | Shift+Tab does |
|---|---|---|
| `tab` **(default)** | cycles completions inline, classic PowerShell | opens the selection dropdown |
| `menu` | opens the dropdown: arrow keys select, Enter accepts, Esc cancels | cycles inline |
| `predictive` | dropdown **plus** inline history predictions | cycles inline |

```powershell
zeta completion menu      # switch and persist
zeta completion tab       # back to classic
zeta completion           # what is actually bound right now
```

```jsonc
{ "features": { "completion": "menu" } }
```

`predictive` requires PSReadLine 2.2+ (PowerShell 7); on 5.1 it refuses with an explanation
instead of silently doing nothing. The alternate style is always one chord away on Shift+Tab,
so switching modes never leaves you without completion.

In Git Bash, `zeta` also completes commands, subcommands, themes, plugins, config keys and
values. Readline colours the candidates and the matched prefix from the active theme; Zeta
merges its entries into `LS_COLORS` and keeps your own entries, your inputrc settings, and
`ZETA_COMP_PREFIX_COLOR` / `ZETA_COMP_ITEM_COLOR` overrides. Readline reads `LS_COLORS` at
shell start, so a theme change shows in the next Bash session (or `zeta shell bash`). Zeta
sets `INPUTRC` to a generated file that enables completion colours and then includes your
own inputrc, so your explicit settings still win.

### One terminal, two shells

```powershell
zeta shell list          # pwsh / Windows PowerShell / Git Bash / WSL, with paths
zeta shell bash          # enter Git Bash here
zeta shell tab bash      # open a peer Windows Terminal tab in this directory
zeta shell tab pwsh
```

**In-place handoff** (`zeta shell bash`): Git Bash starts in the current directory, and when you
`exit`, PowerShell moves to **the directory bash ended in** - not the one you left. The return
trip works because Zeta hands bash a generated rcfile that records `$PWD` on `EXIT`; a child
process cannot change its parent's directory, so the parent reads it back and `Set-Location`s.

**Peer tabs** (`zeta shell tab ...`): a sibling tab at the same directory (`wt -w 0 new-tab -d`).
`Ctrl+Tab` jumps between them, each keeps its own history and prompt, and both are themed by the
same fragment.

`zeta shell pwsh` nests PowerShell in place; nesting cannot inherit a child's final directory,
so use a tab when you need two independent sessions.

### Same look, both shells

Bash is not a second-class guest. `zeta shell bash` hands bash a generated theme file, so the
bash prompt renders the **same theme**: same pill, same colours, same glyphs, same truncation.
Gradient pills are compiled into `theme.bash` and rendered per character in truecolor too;
the generated theme also exports compact xterm lookup tables for constant-time 256/16-colour
quantisation, and rendered pills are cached across prompts. Regression tests assert the
visible prompt, the gradient pill length and every non-gradient colour byte match. The context segment matches too: an
elevated shell shows the lock and user, and SSH shows the arrow and user@host. Regression tests
assert the two prompts match after stripping ANSI, both under home and outside it, and in the
Windows temp folder.

| | PowerShell | Git Bash |
|---|---|---|
| prompt | `Write-ZetaPrompt` | `__zeta_build_prompt` |
| theme source | theme JSON | same JSON, compiled to `~/.zeta/theme.bash` |
| `zeta theme list` / `set` | native | native (set shells out to PowerShell) |
| `zeta doctor` | full matrix | bash-side check |
| `z` jump | plugin | not in bash (use `zeta shell tab bash` for a peer session) |

**Live, not copied once.** Changing the theme in either shell rewrites `~/.zeta/theme.bash`;
the other shell notices on its next prompts (mtime check every 10 prompts) and re-renders.
No restart, no reload command.

To theme Git Bash launched from the Start Menu (not via `zeta shell bash`):

```powershell
Install-ZetaBashProfile      # idempotent marker block in ~/.bashrc
```

### Split view: both shells at once

```powershell
zeta shell split bash     # bash beside your PowerShell, same directory
zeta shell split pwsh     # the other direction
```

A real Windows Terminal split pane (`split-pane -V`), not a tab: you see both prompts at the
same time and move between them with the pane keys. Both start in the current directory.
It must run **inside** Windows Terminal (that's where `wt -w 0` can split); outside it, Zeta
tells you so instead of silently doing nothing — use `zeta shell tab` there.

### Colour studio

```powershell
zeta ui                   # opens a local colour editor
```

Loopback-only (`127.0.0.1`) and token-gated, so nothing else on the machine can rewrite your
theme. Edit the 12 palette colours with live preview, rename to **save as a new theme**, and
**Delete** puts a built-in back (built-ins themselves are never touched — editing one creates a
deletable user override). **Apply after save** is on by default.

Saving recompiles the bash view and both shells pick it up within a few prompts — the caches are
mtime-aware, so no reload command is needed. Jump straight to a theme with
`zeta theme edit tokyo-night`.

### When the switch misbehaves

```powershell
zeta shell diagnose
```

The handoff has five links — Git Bash, the bash runtime, the compiled theme, the rcfile and the
cwd token. This checks each one and names the broken link instead of leaving you guessing.

### Themes

`nova` (default, deep-space HUD) · `polar` (light, arctic daylight) · `zeta` (house theme,
indigo/cyan) · `tokyo-night` · `catppuccin-mocha` · `nord` · `gruvbox-dark` · `synthwave`

Theme JSON controls the palette and the layout independently, so re-colouring never means
editing layout, and layout changes never mean touching colours.

```jsonc
{
  "palette": { "bg": "#1a1b26", "accent": "#7aa2f7", "ok": "#9ece6a", "err": "#f7768e" },
  "prompt": {
    "left":  [ { "segment": "dir", "style": "pill", "gradient": ["cyan", "info", "magenta"], "fg": "bg", "bold": true },
               { "segment": "git", "style": "plain", "fg": "ok" } ],
    "right": [ { "segment": "duration" }, { "segment": "clock" } ]
  }
}
```

Drop your own into `%LOCALAPPDATA%\Zeta\themes\` — user themes override built-ins by name.

The same palette also drives the rest of the shell through resolved theme surfaces:

- **Line editor and autocomplete:** PSReadLine syntax tokens, selection, continuation prompt,
  inline and list predictions, and completion-menu colours (version-gated per PSReadLine).
  `zeta` and `Set-ZetaTheme` / `Get-ZetaTheme` completions carry descriptions, active-theme
  markers, and config key/value choices.
- **PowerShell 7 features:** `$PSStyle` formatting (errors, warnings, verbose/debug, table
  headers, feedback), progress, file listings, and script/archive extension colours.
- **Terminal chrome:** Windows Terminal colour scheme, tab colour, cursor and selection, plus
  themed Bash `PS2` continuation prompt, exported palette/ANSI variables, and themed Bash Tab
  completion (candidates and matched prefix; existing `LS_COLORS` entries and inputrc settings
  win).
- **Studio and diagnostics:** Studio previews syntax, completion and feature colours live;
  `zeta doctor` reports theme wiring and theme contrast; `zeta theme preview [name]` shows
  every surface, a row of palette swatches and the WCAG AA contrast report. All 8 shipped
  themes pass all 27 checked pairs; the suite also tests the warning path with a temporary
  low-contrast probe theme.

### Plugins

Each plugin is a folder with `plugin.json` + `plugin.ps1`. User-facing commands are defined with
`function global:…`; helpers use `function script:…` so they stay inside the module.

```
Plugins/z/
  plugin.json   { "name": "z", "requires": [] }
  plugin.ps1
```

## Configuration

`%LOCALAPPDATA%\Zeta\config.json` (created on demand; defaults are merged in, so you only write
what you change). Environment overrides always win: `ZETA_THEME`, `ZETA_GLYPHS`, `ZETA_COLOR`,
`ZETA_WIDTH`, `ZETA_NO_ASYNC`, `ZETA_NO_CORE`, `ZETA_NO_BANNER`, `ZETA_SHELL_INTEGRATION`,
`ZETA_ROOT`. `Get-ZetaConfigCatalog` lists every key with its description and fixed choices;
`zeta config`, completion and the Bash bridge all read that one catalog.

```jsonc
{
  "theme": "nova",
  "plugins": ["core", "git", "z", "history"],
  "prompt": { "duration": true, "rightAlign": true, "notifyThresholdMs": 10000 },
  "features": { "shellIntegration": true, "notifications": true, "hyperlinks": true, "banner": true },
  "cache":  { "git": 2000, "langs": 60000 }
}
```

## How it works (short version)

```
profile -> Import-Module Zeta -> Initialize-Zeta
                                    |
        prompt()  ->  render (PowerShell)  <-  TTL cache  <-  background runspace
                                    |                            |
                                    +-->  zeta-core.exe (Rust): git state, frecency index
                                    +-->  OSC protocols + clickable dir + progress/notify
```

- **PowerShell owns composition.** Themes, layout, gradients, ANSI, OSC protocols, plugins, all
  user-facing cmdlets. This is the part you are meant to hack on.
- **Rust owns sensors.** One static binary, **zero crate dependencies**, 279 KB. It reports git
  state and maintains the frecency index. If it is missing, every sensor has a pure-PowerShell
  fallback — the shell degrades, it never breaks.
- **The prompt never blocks.** Segments declare a TTL; stale values are served while a single
  background runspace refreshes them. Rendering is memoised on a state signature.
- **Three glyph tiers and three colour depths**, auto-detected, so a fresh Windows install with
  no Nerd Font and no truecolor still looks deliberate. In Windows Terminal, Zeta sets the
  console output to UTF-8 on start, so Windows PowerShell 5.1 gets the Unicode tier too.
- **Fast sensors.** Battery uses the WinForms power-status API (microseconds after first load),
  and project-language detection uses native filtered file lookups — no more scanning thousands
  of files in `%TEMP%` on a synchronous render.

Full design rationale and alternatives considered: [`docs/PLAN.md`](docs/PLAN.md).
Roadmap to 3.0, with milestones and exit criteria: [`ROADMAP.md`](ROADMAP.md).
Measured numbers and limitations: [`docs/MEASURED.md`](docs/MEASURED.md).
Release notes: [`CHANGELOG.md`](CHANGELOG.md).

## Develop

```powershell
.\build.ps1              # cargo test + cargo build + parse check + stage binary
.\tests\Verify.ps1       # 86 checks, no Pester needed, runs on 5.1 and 7
.\package.ps1            # zip + nupkg + staging tree + checksums + bootstrap installer
cargo test --manifest-path crates/zeta-core/Cargo.toml
```

Module layout:

```
src/Zeta.psd1, Zeta.psm1
src/Private/   Compat Config Theme ShellIntegration Render Cache Sensors Segments Bash Studio Nova Prompt Plugins Terminal
src/Public/    Initialize-Zeta, Nova commands, theme/plugin/diagnostics/lifecycle commands, zeta dispatcher
src/Plugins/   10 plugins
src/Themes/    8 JSON themes + nova-logo.txt
src/Shell/     bash runtime
crates/zeta-core/  Rust sensor (std only)
package.ps1, install.ps1, .github/workflows/ci.yml, release.yml
```

## Uninstall

```powershell
Uninstall-Zeta               # remove the profile block only
Uninstall-Zeta -RemoveModule # also delete the installed module
```

---

## Project files

| File | What is in it |
|---|---|
| [`CHANGELOG.md`](CHANGELOG.md) | Release notes for 2.1.2 NOVA and earlier |
| [`ROADMAP.md`](ROADMAP.md) | Full roadmap to 3.0: milestones, exit criteria and parked ideas |
| [`docs/BLOG.md`](docs/BLOG.md) | Why this exists, how the prompt is built, what the numbers are |
| [`docs/MEASURED.md`](docs/MEASURED.md) | Every number quoted in the blog, with the command and host |
| [`docs/PLAN.md`](docs/PLAN.md) | Design decisions and the open questions |
| [`index.html`](index.html) | The landing page for the site (GitHub Pages and Freebuff Sites) |
| [`tests/Verify.ps1`](tests/Verify.ps1) | 86 checks, no Pester needed |
| [`package.ps1`](package.ps1) | Builds the release bundle and Gallery package |
| [`crates/zeta-core`](crates/zeta-core) | The Rust sensor, no crate dependencies |

## Roadmap to 3.0

The next major release is **v3.0**, planned in four milestones:

- **v2.2 — parity and speed:** all 20 segments in PowerShell and Git Bash, and measured startup budgets.
- **v2.3 — access and trust:** accessible plain prompt, PowerShell Gallery install, safe terminal settings merge and profile migration.
- **v2.4 — workflow and integrations:** interactive TUI, optional persistent sidecar, signed remote plugins, zsh prompt export and editor terminal notes.
- **v3.0 — stable release:** frozen contracts, full verification and launch docs.

Read the milestones, exit criteria and parked ideas in [`ROADMAP.md`](ROADMAP.md). Dates are not promised.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, checks and pull request rules. Please follow the [Code of Conduct](CODE_OF_CONDUCT.md). Report security problems privately as described in [SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).

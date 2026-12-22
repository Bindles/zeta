# I turned my PowerShell into an editor

*A prompt framework with themes, plugins, a Rust sensor, a Bash bridge and a
theme editor. 6.8 ms per prompt on Windows PowerShell 5.1, 3.4 ms on PowerShell 7
(NOVA default theme, async warm).*

I use PowerShell all day. I like it. What I did not like was the flat prompt, the
copy-pasted profile, and the small commands I type every day that I had no place
to keep.

`oh-my-zsh` solved this for Bash years ago. PowerShell had the same problem and
no same answer. So I built one: **Zeta**.

Zeta does not replace PowerShell. Every cmdlet, module and .NET type stays. Zeta
adds a prompt, a plugin loader, a directory jump, a terminal theme and a bridge to
Git Bash.

## Update: 2.1.2 NOVA

Version 2.0.0 was the futuristic refresh. The old 1.1.0 code is saved as tag
`v1.1.0` and branch `snapshot/v1.1.0`.

Version 2.1.0 polishes it: a light `polar` theme (8 themes total), gradient directory
pills on every shipped theme, a gradient rule and sparkline in the HUD and banner,
palette swatches in `zeta theme preview`, theme-driven terminal scheme names and font
size, and a cleanup pass that shares the gradient, segment-style, git-summary and
dashboard data code between PowerShell and Bash. Version 2.1.1 speeds up Bash gradients
with constant-time 256/16-colour quantisation (exported xterm lookup tables) and a
rendered-pill cache. Version 2.1.2 raises the low-contrast `muted` and `err` entries in
`tokyo-night`, `nord`, `gruvbox-dark` and `catppuccin-mocha`, so all 8 shipped themes
pass all 27 WCAG AA checks.

- **`nova` theme (new default):** deep-space palette with a gradient directory pill
  (ion cyan to violet to plasma magenta), git pill, duration, battery, date and clock.
  8 themes ship in total, including the light `polar` theme.
- **Gradient engine:** multi-stop text and background gradients in truecolor, with
  256 and 16-colour quantisation. Git Bash compiles the same stops and renders the
  same per-character gradient pill in truecolor, 256 and 16-colour modes; its
  quantiser is constant-time and rendered pills are cached across prompts.
- **Terminal protocols:** OSC 133 A/B/C/D prompt marks, OSC 7 and OSC 9;9 working
  directory, OSC 9;4 taskbar spinner/clear, OSC 8 clickable directory link, and
  OSC 777 notification for commands longer than 10 seconds. The Windows Terminal
  fragment also enables `autoMarkPrompts` and `showMarksOnScrollbar`.
- **`zeta dash`:** an orbital command deck with host, shell, git, languages, sensor,
  worker, plugins, feature flags and a latency sparkline. `zeta dash watch` refreshes
  it live; `-Json` and `-Plain` are available for scripts.
- **`zeta nova`:** one command to apply the theme, protocols, banner and terminal
  profile. `Install-ZetaProfile` covers feed/Gallery installs.
- **Theme preview and contrast:** `zeta theme preview <name>` shows every themed
  surface, a row of palette swatches and the WCAG AA contrast report. All 8 shipped
  themes pass all 27 checked pairs.
- **Packaging:** `package.ps1` builds `Zeta.zip`, `Zeta-<version>.zip`,
  `Zeta.<version>.nupkg`, a staging tree and SHA256 checksums. A tag push runs the
  release workflow. Anyone can install with one line:
  `irm https://github.com/Bindles/zeta/releases/latest/download/install.ps1 | iex`.

The new default prompt was measured on 2026-12-17, width 100, truecolour, unicode,
no repository in the folder: **3.42 ms** P50 on PowerShell 7.6.11 and **6.75 ms** on
Windows PowerShell 5.1 (async, warm). Synchronous rendering is 13.54 ms and 26.42 ms.
A 40-sample warm async re-check on 2.1.0 measured **3.97 ms** on PowerShell 7.6.11 and
**6.86 ms** on Windows PowerShell 5.1, within noise.
Two slow sensors were fixed on the way: battery now uses the WinForms power-status
API, and language detection uses native filtered file lookups instead of scanning
whole parent folders with `Get-ChildItem`.

## What the prompt shows

```
╭─ ▸ ~/dev/zeta  ◆ feat/terminal ↑1 +2 ~1 ?3                    ◴ 1.24s 14:03
╰─❯
```

There are 20 segments: directory, git branch and status, language markers,
Kubernetes and AWS context, virtualenv, last exit code, command duration and a
clock. A theme is a JSON file that names the segments, their colours and their
style. Eight ship with it (`nova` is the default, plus the light `polar` theme), every
one paints the directory pill with a palette gradient, and `zeta theme set nord` takes
effect at once.

## The `+-` prompt was a fallback

I opened Windows Terminal on a fresh tab and saw this:

```
+- ~ ~                                          16:26
+-> PS>
```

Three bugs stacked on top of each other:

1. Windows PowerShell 5.1 starts in code page 437. Zeta detected that and picked
   its ASCII glyph tier, where corner and dash were `+` and `-`.
2. The prompt wrote itself with `[Console]::Out.Write` and returned an empty
   string. The host then added its own `PS>` after it.
3. The `dir` segment added a home icon to a path that already showed `~`.

Version 1.1.0 fixes all three. In Windows Terminal Zeta sets the console output
encoding to UTF-8 on start, so 5.1 gets real Unicode glyphs (`╭─`, `❯`). The
prompt now returns its text to the host, the way PowerShell expects, so no ghost
`PS>` appears. Home shows one `~`. The ASCII fallback is redesigned to be plain:
no corner, no dash, no box art, just `folder  git` and `>`. A personal profile
line that printed a red `CommandNotFoundException` on startup is gone too.

Git colour now follows state in the default themes (green clean, amber dirty,
red conflict), and the command timer starts at 500 ms. New commands: `zeta theme
next` / `prev`, `zeta config get` / `set`, `zeta segments`, and Tab completion
for `zeta` commands, themes, plugins and shells.

## The prompt is fast because it does not block

The first version read git in the prompt path. On a large repository that costs
tens of milliseconds and you feel every one of them.

The fix is two parts:

1. A **sensor** reads the slow state (git, language markers, environment) and
   never changes anything.
2. A **renderer** draws segments from a cache. If the cache is stale, the prompt
   draws what it has and asks the worker for a fresh reading.

Measured on my machine, width 100, truecolour, no repository in the folder, NOVA
default theme (2026-12-17):

| Host | Mode | P50 | P95 |
|---|---|---|---|
| Windows PowerShell 5.1 | async (warm) | **6.75 ms** | 10.53 ms |
| Windows PowerShell 5.1 | blocking | 26.42 ms | 29.15 ms |
| PowerShell 7.6.11 | async (warm) | **3.42 ms** | 6.07 ms |
| PowerShell 7.6.11 | blocking | 13.54 ms | 17.46 ms |

The asynchronous path is 3.9 times faster on 5.1 and 4.0 times faster on 7 for the
richer NOVA prompt. (Earlier runs: 1.0.0 on PowerShell 7.6.6 measured 4.48 ms; 1.1.0
with the `zeta` theme measured 5.50 ms on 5.1 and 3.38 ms on 7.6.11. A 40-sample warm
re-check on 2.1.0 measured 6.86 ms and 3.97 ms, within noise. All runs are in
`docs/MEASURED.md`.)

Startup is the honest weak point: 661 ms to the first prompt on PowerShell 7 and
about 1.1 s on 5.1 (measured on 1.0.0; not re-measured since). Most of that is module
import and the one-time worker warm-up, not the prompt.

## The sensor is written twice

`zeta-core` is a Rust program that answers two questions: what is the git state
of this directory, and what are the most used directories? It has no crate
dependencies and it is 279 KB.

You do not need it. Set `ZETA_NO_CORE=1` and the same answers come from pure
PowerShell. The test suite runs both and compares the results, because two
implementations of the same idea drift apart unless something checks them.

## The terminal part

Two things in Zeta are about the terminal, not the prompt.

**`zeta shell bash`** starts Git Bash in the current directory. When you `exit`,
PowerShell moves to the directory Bash ended in, not the one you left. A child
process cannot change its parent's directory, so Zeta writes the path to a file
and reads it on return. It sounds small. It removes a daily annoyance.

**`Install-ZetaTerminalProfile`** writes a Windows Terminal fragment with a
matching colour scheme — named by the theme's `terminal.name`, for example
`Zeta Polar` or `Zeta Tokyo Night` — and a profile called `Zeta - <theme>` whose font
size follows `terminal.fontSize` in `config.json` (default 11). It never edits
`settings.json`. Windows Terminal reads fragments from the user folder, so a bad
theme cannot break your settings.

## Completion

Tab is the key people argue about. Zeta gives you three modes:

| Mode | Tab | Shift+Tab |
|---|---|---|
| `tab` (default) | cycles inline, classic | opens the dropdown |
| `menu` | opens the dropdown | cycles inline |
| `predictive` | dropdown plus history predictions | cycles inline |

`zeta completion menu` switches and saves. Predictive mode needs PSReadLine 2.2,
so on 5.1 Zeta says why it cannot, instead of silently doing nothing.

## The theme editor

`zeta theme edit` starts a small web page on the loopback address. It edits the
palette and previews the prompt, syntax line, completion dropdown and feature
colours. No Node, no web server module, no network: a raw listener and a token
that guards every save. Save, and both the PowerShell and the Bash prompt pick up
the change without a restart. `zeta theme preview <name>` shows the same surfaces
in the terminal, including autocomplete, formatting, file listings and tab colours,
plus a row of palette swatches and the WCAG AA contrast report.

## Testing

`tests/Verify.ps1` runs 86 checks with no Pester: theme parsing, colour output,
glyph fallback (including the plain ASCII prompt and the single `~` at home),
layout at narrow widths, git sensor parity between Rust and PowerShell, git
state colour, the frecency index, plugin loading, completion bindings and `zeta`
argument completion with theme and config metadata, the shared config catalog and
theme completion helper, Bash Tab completion with themed colours and user overrides,
the `theme next/prev/preview` and `config get/set` commands, full PSReadLine
completion/prediction roles,
PowerShell 7 `$PSStyle` roles, minimal custom-theme resilience, the segment
catalogue, the terminal fragment and the doctor. The NOVA checks cover the
gradient helpers and theme, the exact OSC protocol bytes, live-prompt integration
and clickable directory, clean capture mode, the dashboard (text, JSON, banner),
`zeta nova` persistence, new completion words and the prompt marks in the terminal
fragment. The 2.1 checks cover gradient pills on every shipped theme, the light
`polar` palette and WCAG AA contrast (all 8 shipped themes pass all 27 pairs; a
temporary low-contrast `contrast-probe` theme exercises the warning paths in preview
and doctor), the three-line banner, plain dashboard output with no ANSI, the terminal
fragment's theme scheme name and font size, and the constant-time Bash quantiser and
pill cache. A NOVA parity check compares the Bash and PowerShell prompts: visible
text, gradient pill length and every non-gradient colour byte must match (one RGB
channel can differ by 1 at a rounding boundary because .NET uses doubles and Bash
uses exact rationals). Both parity comparisons strip ANSI and mask the clock so a
minute rollover cannot make them flake. It passes on Windows PowerShell 5.1
(86/86) and on PowerShell 7 (86/86).

## Install

```powershell
irm https://github.com/Bindles/zeta/releases/latest/download/install.ps1 | iex
```

That downloads the latest GitHub release, verifies its SHA256 checksum and runs
the installer. From a checkout, `git clone https://github.com/Bindles/zeta`, then
`.\install.ps1`. Releases also attach `Zeta.zip`, `Zeta.2.1.2.nupkg` and
`Zeta.sha256`. The installer copies the module to your user module folder, builds
the Rust sensor when `cargo` is present, and adds a marked block to your PowerShell
profile and your `~/.bashrc`. No admin rights.

## Roadmap to 3.0

Zeta 2.1.2 is the current release. The full plan to 3.0 is in
[ROADMAP.md](../ROADMAP.md). It has four milestones, and each one ships only when
its checks pass:

- **v2.2 — parity and speed:** complete the 20 prompt segments in Git Bash (13
  render today) and measure and reduce startup time on PowerShell 5.1 and 7.
- **v2.3 — access and trust:** an accessible plain prompt (`ZETA_PLAIN=1`),
  PowerShell Gallery publishing, an optional Windows Terminal settings merge, and
  a profile migration helper.
- **v2.4 — workflow and integrations:** a full-screen TUI for path jump, git branch
  switch and process kill; an optional persistent `zeta-core` sidecar; signed remote
  plugins pinned to a commit; zsh prompt export; and notes for VS Code and
  JetBrains terminals.
- **v3.0 — stable release:** freeze the config, theme, plugin and sidecar contracts,
  run the full verification matrix on 5.1 and 7, test clean install and upgrade, and
  refresh the docs, website and blog.

There are no promised dates. What is still missing today:

- PowerShell Gallery publishing is wired into the release workflow, but needs a
  `PSGALLERY_API_KEY` secret; until then use the one-line installer, zip or nupkg.
- The Bash half has fewer segments than the PowerShell half: 13 of the 20 render in
  Bash, while `psversion`, `jobs`, `admin`, `docker`, `history`, `hostname` and `cwd`
  are PowerShell-only. Gradient pills and the whole theme system are shared.
- Startup was 661 ms on PowerShell 7 and about 1.1 s on 5.1 in 1.0.0 and has not been
  re-measured since. Measuring it is the first speed task in v2.2.
- CI runs the suites on Windows, but no human has checked how the prompt feels in
  a live Windows Terminal tab yet; the prompt text and encoding switch are verified
  from a process launched with `WT_SESSION` set.

Source, tests, the landing page and the measured numbers:
<https://github.com/Bindles/zeta> · <https://bindles.github.io/zeta/>.

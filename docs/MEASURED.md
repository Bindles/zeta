# Measured results

Everything here was measured on the machine this was built on. Numbers are only reported where
a command was actually run; anything unmeasured is listed as unmeasured.

## Environment

| | Windows PowerShell | PowerShell |
|---|---|---|
| Version | 5.1.26100.10248 (Desktop) | **7.6.11 (Core)** |
| PSReadLine | 2.0.0 | **2.4.5** |
| Module path | `…\Documents\WindowsPowerShell\Modules\Zeta` | `…\Documents\PowerShell\Modules\Zeta` |
| Predictions | unavailable (2.0) | available, refused when stdout is redirected |

Shared: Windows 11 build 26300, rustc/cargo 1.100.1 (`x86_64-pc-windows-msvc`), sensor
`zeta-core.exe` **279 KB** with zero crate dependencies, no Nerd Font installed.
Windows Terminal is the terminal in use on this machine; visual checks still have no
screenshot automation.

> Note: `Documents` is OneDrive-redirected on this machine, and `$env:OS` is stripped by the
> agent sandbox. Both facts broke naive path/platform assumptions; the code now uses
> `[Environment]::GetFolderPath('MyDocuments')` and `OSVersion.Platform`.

## Test results

| Suite | Windows PowerShell 5.1 | PowerShell 7.6.11 |
|---|---|---|
| `cargo test` (Rust) | **8 passed** | **8 passed** |
| `tests/Verify.ps1` | **86 passed, 0 failed** | **86 passed, 0 failed** |
| `build.ps1` parse check | clean | clean |

The suite covers: theme parsing for all 8 themes, truecolor/256/16-colour SGR emission,
`NO_COLOR`, glyph tiers (including the plain ASCII prompt with no `+-` and the single `~` at
home), two-line rendering, escape-leak detection, narrow-width layout, duration formatting
and its 500 ms threshold, exit-status rendering, git sensor parity between the Rust and
PowerShell implementations, git state colour (clean/dirty/conflict), frecency ranking +
dead-directory pruning, plugin discovery and loading, module-scope plugin helpers, completion
modes (reading the live PSReadLine bindings back), `zeta` argument completion, `zeta theme
next/prev` and `zeta config get/set` persistence, the 20-segment catalogue, predictive-mode
acceptance where supported, delta config persistence, full PSReadLine syntax plus completion /
selection / prediction token acceptance, PowerShell 7 `$PSStyle` formatting and file colours,
the shared theme-surface map across every shipped theme, rich `zeta` and `Set-ZetaTheme`
completion tooltips plus config key/value completion, the shared config catalog (including a
new default key appearing in completion and the Bash bridge), the shared theme completion
helper across every theme completer, the theme contrast check across every shipped theme
(WCAG ratios, preview findings and doctor report), `zeta theme preview`, Studio theme and
live preview surfaces, minimal custom-theme safety in listing/completion, Windows Terminal
tab colour, Bash palette exports and themed `PS2`, Bash Tab completion with themed
`LS_COLORS`/inputrc and user colour preservation, the Windows Terminal fragment, doctor
theme wiring, and the benchmark. NOVA checks cover the gradient helpers
and theme, Bash/PowerShell gradient-pill parity, the exact OSC protocol builders, live-prompt
integration and clickable directory, clean capture mode, dashboard text/JSON/banner,
`zeta nova` persistence, new completion words, and prompt marks in the terminal fragment. The prompt-parity checks compare every shipped theme in bash and PowerShell, including a
block-style variant of each theme in truecolor, 256 and 16-colour modes plus plain colour
mode, and mask dates and `HH:MM` clock text so a rollover cannot flake.

## Prompt latency

`Measure-ZetaPrompt`, warm state, width 100, truecolor, unicode glyphs, no repository in the
working directory, **NOVA default theme**. Run on 2026-12-17 against the source **2.0.0** module.

| Host | Mode | Min | P50 | Avg | P95 | Max |
|---|---|---|---|---|---|---|
| 5.1 | async (warm) | 5.34 ms | **6.75 ms** | 9.66 ms | 10.53 ms | 185.8 ms¹ |
| 5.1 | synchronous | 23.65 ms | 26.42 ms | 26.37 ms | 29.15 ms | 30.42 ms |
| 7.6.11 | async (warm) | 2.42 ms | **3.42 ms** | 5.40 ms | 6.07 ms | 141.8 ms¹ |
| 7.6.11 | synchronous | 11.82 ms | 13.54 ms | 14.01 ms | 17.46 ms | 17.53 ms |

¹ first render in a process pays JIT for the render path. `zeta doctor` discards one warm-up
render before timing, which is why its figure is not skewed by it.

The async design is worth about **3.9×** on 5.1 and **4.0×** on PS7 against the blocking path
for the richer NOVA prompt (more segments plus per-character gradient). Earlier runs with the
older `zeta` theme measured 5.50 ms (5.1) and 3.38 ms (PS 7.6.11) async in 1.1.0, and 4.48 ms
(5.1) and 2.05 ms (PS 7.6.6) in 1.0.0; ±1–2 ms between runs and hosts is normal load noise.

Two fixes came out of measuring NOVA: the battery sensor now uses the WinForms power-status
API instead of `Get-CimInstance Win32_Battery` (80–240 ms per synchronous render), and project
language detection uses native filtered file lookups instead of `Get-ChildItem` (which scanned
thousands of files in the `%TEMP%` parent folder, ~50–220 ms). Gradient stops are parsed once
per render.

## Startup (fresh process → first prompt)

Measured on 1.0.0; not re-measured in 1.1.0, 2.0.0 or 2.1.x (2.0 adds a one-time WinForms load for
the battery sensor and an optional startup banner).

| Host | Import | Initialize | First `prompt` | **Time to prompt** |
|---|---|---|---|---|
| 5.1 (OneDrive profile) | 318 ms | ~608 ms | 188 ms | **~1.1 s** |
| 7.6.6 | 159 ms | 356 ms | 145 ms | **661 ms** |

5.1 phase breakdown: import 223 ms (directory-local), worker runspace + inner module import
142 ms, sensor prime 96 ms, PSReadLine hooks ~70 ms.

**Honest assessment:** 661 ms on PS7 and ~1.1 s on 5.1 are acceptable for a feature-rich
framework, not good. The dominant costs are module import and the one-time worker warm-up, not
the prompt itself. No attempt was made to hide this with a deferred prompt.

## Rust sensor vs PowerShell fallback

Identical results on a purpose-built dirty repository (`feat/terminal`, 1 staged, 1 modified,
1 untracked) — asserted in the suite via `ZETA_NO_CORE=1`:

| Field | Rust (`zeta-core git`) | PowerShell fallback |
|---|---|---|
| branch | `feat/terminal` | `feat/terminal` |
| staged / modified / untracked | 1 / 1 / 1 | 1 / 1 / 1 |
| clean | false | false |

An isolated `zeta-core git` vs `git status` microbenchmark was **not** run, so no speed claim is
made for the native path beyond "one spawn instead of two, same answer".

## Completion modes

Verified against the real PSReadLine key table, not just config state:

| Mode | After switching (`Get-PSReadLineKeyHandler`) |
|---|---|
| `tab` | Tab = `Complete`, Shift+Tab = `MenuComplete` |
| `menu` | Tab = `MenuComplete`, Shift+Tab = `Complete` |
| `predictive` | Tab = `MenuComplete`; on 5.1 refused with an explicit error, on PS7 accepted |

On PS7 with **redirected stdout**, PSReadLine itself refuses predictions:
*"The predictive suggestion feature cannot be enabled because the console output doesn't
support virtual terminal processing or it's redirected."* Zeta now surfaces that exact reason
instead of a generic warning, and `zeta doctor` flags the mismatch. In a real terminal window
the same call is expected to succeed — that visual confirmation is still outstanding.

## PSReadLine colour values

`Set-PSReadLineOption -Colors` accepts `ConsoleColor`, ANSI, or `#rrggbb`, and the ANSI form is
version-sensitive: on 5.1 the backtick-e escape does not exist, so an "ANSI" string is literally
`e[38;…` and is rejected. Zeta passes hex, which 2.0 and 2.4 both accept. The suite asserts the
call actually succeeds rather than assuming it.

## Bugs that only PS7 (or only the sandbox) exposed

1. **Installer binary suffix** — chosen from `PSEdition -eq 'Desktop'`, so under PS7 (`Core`) it
   looked for `zeta-core` with no `.exe` and aborted. Now keyed off `OSVersion.Platform`.
2. **`$env:OS` is not reliable** — the sandbox strips it. Any platform check relying on it is
   wrong; `OSVersion.Platform` is the portable signal.
3. **`Documents` is OneDrive-redirected** — `$HOME\Documents` is not the real path.
4. **Predictions fail silently when redirected** — now reported with PSReadLine's own message.

## Shell handoff (PowerShell + Git Bash)

Verified end to end without a terminal window, because every step is data:

| Assertion | Result |
|---|---|
| `Get-ZetaShell` finds pwsh, Windows PowerShell, Git Bash, WSL | pass (Git Bash at `C:\Program Files\Git\bin\bash.exe`, 5.3.15) |
| Generated rcfile is valid bash (`bash -n`) | pass, exit 0 |
| `bash --rcfile … -i -c 'cd /c/Windows; exit'` records its final dir | pass, token contains `/c/Windows` |
| posix -> Windows conversion restores `C:\Windows` | pass |
| Windows Terminal tab args target the same directory | pass (`new-tab`, `-d`, path, title) |
| Missing Git Bash gives an actionable error | pass (`winget install --id Git.Git`) |

Remaining unverified: the *feel* of an interactive `zeta shell bash` session (prompt, arrows,
Ctrl+D), and a real Windows Terminal tab actually opening and jumping with `Ctrl+Tab`. Both need
a human at a window.

## Bash parity (0.4.0)

The strongest evidence is a regression test rather than a claim: both prompts are rendered at
width 100 with the same theme and working directory, ANSI is stripped, and the two strings must
match exactly.

| Assertion | Result |
|---|---|
| `Export-ZetaBashTheme` output passes `bash -n` | pass |
| bash prompt == PowerShell prompt (stripped) | **identical** (`╭─ ▸ ~/projects/Default … 16:44` / `╰─❯`) |
| `zeta` exists in bash and lists all 8 themes | pass |
| `nova` gradient pill: Bash vs PowerShell visible text, gradient sequence count and non-gradient colours | identical (a channel can differ by 1 at a rounding boundary) |
| theme change republishes `~/.zeta/theme.bash` | pass |
| generated rcfile boots the runtime with the right theme | pass (`gruvbox-dark\|function`) |
| `~/.bashrc` hook is idempotent and keeps user lines | pass |

## Studio, split and diagnosis (0.5.0)

| Assertion | Result |
|---|---|
| Studio starts on a free loopback port and answers `/api/state` | pass |
| `POST /api/save` writes the user theme file | pass |
| save recompiles `theme.bash` (`ZETA_THEME='studio-test'`) | pass |
| `POST /api/activate` persists the active theme | pass |
| `Stop-ZetaThemeStudio` shuts the job down cleanly | pass |
| split-pane arguments target the same directory | pass (`split-pane -V -d C:\Windows`) |
| `zeta shell diagnose` reports every link green | pass |
| external config write is picked up without reload | pass (flips on the 3rd read) |

Unverified: the studio's *appearance* in a browser (the API is tested, the page is not
screenshotted), and the split pane actually appearing on screen - Windows Terminal has never
launched in this environment.

## Prompt polish (1.1.0)

| Assertion | Result |
|---|---|
| Fresh 5.1 profile load with `WT_SESSION` set | pass: console code page becomes **65001**, tier `unicode`, module **1.1.0**, `prompt()` returns a `String` |
| Home prompt (5.1, unicode) | `╭─ ~` on line 1 and `╰─❯ ` on line 2 — a single tilde, no `~ ~` |
| Coloured line width at width 100 | 100 visible columns on both lines (ANSI stripped) |
| ASCII tier, truecolor | plain ` C:/project … 16:51` / `> ` — no `+-` or `+->` art |
| `zeta theme next/prev` | cycles all 6 themes and wraps |
| `zeta config get/set` | writes the delta to `config.json` and reads it back |
| `zeta segments` | lists 20 ids with descriptions |
| `zeta` Tab completion | commands, themes, plugins and shells complete via `TabExpansion2` on 5.1 and 7; Bash completes commands, themes, plugins, config keys and values |
| Personal profile startup error | removed the stray `Watup420!!lc` line; profile loads with no error |
| Git Bash prompt parity with clock + `/tmp` changes | pass on both hosts |

Unverified: how the installed prompt looks inside a live Windows Terminal tab (the original
`+-` screenshot came from the old 1.0.0 module; the new output above is from a process, not a
screenshot), legacy conhost rendering on 5.1, and interactive PSReadLine redraw behaviour.

## NOVA (2.0.0)

| Assertion | Result |
|---|---|
| `nova` theme defines a gradient pill; `Get-ZetaGradientColor` midpoint `#000000`→`#ffffff` is `#808080` | pass |
| Gradient text uses `38;2;`, gradient pill emits `48;2;` per character, rendered NOVA prompt has ≥10 gradient background sequences | pass |
| Exact OSC bytes: `133;A`, `133;D;7`, `9;4;0`, `9;4;3`, `777;notify;...`, `8;;file:///...`, `file:///C:/Users/me/my%20project` | pass |
| Live prompt (`ZETA_SHELL_INTEGRATION=1`) contains `133;A`, `133;B`, OSC 7, OSC 9;9, `9;4;0` reset and an OSC 8 directory link; stripped text has no OSC leak; `-Capture` has no marks | pass |
| Dashboard plain text shows `ZETA // NOVA`, `ORBITAL COMMAND DECK`, `LATENCY PULSE` and `COMMAND DECK` with no ANSI; JSON includes version, Features and History; banner text renders | pass |
| `zeta nova -NoBanner` selects/persists `nova`, enables shell integration, notifications, hyperlinks and banner; effective theme after cache reset is `nova` | pass |
| Completion includes `nova`, `dash`, `watch`, `banner`, theme descriptions and config keys/values; terminal fragment enables `autoMarkPrompts`, `showMarksOnScrollbar` and a themed `tabColor` | pass |
| `tests/Verify.ps1` on Windows PowerShell 5.1 and PowerShell 7.6.11 | **86 passed, 0 failed** on both (2.1.0) |
| Bash Tab completion in a live readline session | candidates coloured with the active theme role; a user inputrc `set colored-stats off` stayed off; config keys and values complete case-insensitively |
| `package.ps1` locally | zip 270 KB, nupkg 241 KB, staging tree, `Zeta.sha256`, bootstrap `install.ps1` produced |
| One-line release installer | not exercised against GitHub before the release exists; bootstrap path downloads `install.ps1`/`Zeta.zip`/`Zeta.sha256`, verifies SHA256 and runs the inner installer |

Gradient pills, OSC sequences and the banner were verified as strings from fresh processes, not
screenshotted in a Windows Terminal tab.

## NOVA polish (2.1.x)

| Assertion | Result |
|---|---|
| 8 shipped themes; every directory pill declares a palette gradient | pass |
| Light `polar` theme: all 27 WCAG AA palette pairs pass | pass |
| All 8 shipped themes pass all 27 WCAG AA palette pairs (2.1.2 palettes) | pass |
| Contrast warning paths (preview, doctor) exercised with a temporary low-contrast probe theme | pass |
| All-theme Bash/PowerShell parity with gradients, including block-style variants in truecolor, 256, 16-colour and plain modes | pass |
| Dashboard plain mode emits no ANSI; banner has title, rule and hint lines | pass |
| Terminal fragment uses the theme's `terminal.name` (`Zeta Tokyo Night`) and the configured `terminal.fontSize` | pass |
| `tests/Verify.ps1` | **86 passed, 0 failed** on Windows PowerShell 5.1 and PowerShell 7.6.11 |

A 40-sample warm async re-check on 2.1.0 gave **3.97 ms** P50 on PowerShell 7.6.11 and
**6.86 ms** P50 on Windows PowerShell 5.1, within noise of the 2.0.0 run above (the first
run in the same process was slower, 5.91 ms and 8.99 ms, on a loaded machine).

## What is still not verified

1. **Interactive feel** — predictive suggestions, dropdown navigation, Esc/Enter behaviour,
   selection/list-prediction colours and syntax-colour rendering are configured and asserted
   structurally, but this environment is non-interactive, so no human-equivalent check was
   possible. The Studio editor/completion preview is checked through its API and JavaScript
   syntax, not screenshotted in a browser.
2. **Nerd Font rendering** — no Nerd Font is installed; the `nerd` tier is tested structurally
   only. The `unicode` prompt was captured after the 1.1.0 install and the `ascii` fallback was
   inspected in text, but neither was re-screenshotted in a terminal window.
3. **Windows Terminal fragment appearance** — generated and validated as JSON; the themed
   `Zeta - <theme>` profile and its `terminal.name` colour scheme have not been screenshotted.
4. **Non-Windows hosts** — nothing was run on macOS/Linux; the code paths exist but are
   untested, so no claim is made.
5. **Bash completion colours after a live theme switch** — readline reads `LS_COLORS` at
   shell start, so the new theme shows in the next Bash session (or `zeta shell bash`). Zeta
   sets `INPUTRC` to a generated file that includes the user's own inputrc after its defaults.

## Reproduce

```powershell
.\build.ps1
.\tests\Verify.ps1                      # current host
powershell -NoProfile -File .\tests\Verify.ps1   # 5.1
Import-Module .\src\Zeta.psd1 -Force
Initialize-Zeta
Measure-ZetaPrompt -Count 100
Measure-ZetaPrompt -Synchronous -Count 30
# ./tests/Verify.ps1 reports 86 checks; both hosts must show 86 passed, 0 failed
```

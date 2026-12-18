# Changelog

## 2.1.2 — accessible palettes

- **Every shipped theme passes WCAG AA:** raised the low-contrast palette entries in
  `tokyo-night` (`muted`), `nord` (`muted`, `err`), `gruvbox-dark` (`muted`, `err`) and
  `catppuccin-mocha` (`muted`), so all 8 built-in themes pass all 27 checked text/background
  pairs (4.5:1 for body text, 3:1 for secondary and status text).
- **Contrast tests use a probe theme:** the suite now asserts every shipped theme has zero
  contrast findings and exercises the warning paths (preview, doctor) with a temporary
  low-contrast `contrast-probe` theme instead of pinning failures in shipped themes.

## 2.1.1 — faster Bash gradients

- **Constant-time Bash quantisation:** the generated Bash theme exports compact xterm lookup
  tables (nearest cube level per channel, greyscale base/step/count), so 256- and 16-colour
  gradient quantisation resolves in constant time per character instead of scanning the
  palette. Older generated themes fall back to the full scan.
- **Gradient pill cache:** the Bash runtime caches rendered gradient pills (bounded to 32
  entries, keyed by mode, colour, weight, stops and text), so repeat prompts skip the
  per-character interpolation.

## 2.1.0 — NOVA polish

- **New light theme `polar`:** an arctic daylight palette with deep-ocean ink and glacier-blue
  gradient pills. There are now 8 shipped themes, and every shipped theme's directory pill
  uses a palette gradient in truecolor, 256 and 16 colours, in PowerShell and Bash.
- **Sharper HUD and banner:** `zeta dash` adds a gradient rule, a gradient latency sparkline,
  cache/boot and clock telemetry, and a live spinner frame in `watch`; the startup banner adds
  a gradient rule; `zeta theme preview` shows colour swatches next to each palette hex.
- **Terminal fragment wiring:** the Windows Terminal colour scheme uses the theme's
  `terminal.name` (`Zeta Tokyo Night`, `Zeta Polar`, ...) and the profile honours
  `terminal.fontSize`.
- **Simpler code:** one gradient stop/interpolation implementation feeds hex lookup, gradient
  text and gradient pills; one segment-appearance resolver feeds PowerShell segments and the
  Bash theme compiler; one git summary feeds the prompt and the HUD; the dashboard reads
  config once per frame; Studio shares one JSON-body parser. Removed unused dead switches
  (`prompt.transient`, `prompt.spacer`, `features.autoUpdateCheck`) and unreachable helpers.
- **Tests:** `tests/Verify.ps1` now has 86 checks, adding gradient pills for every shipped
  theme, the light `polar` theme, plain-mode dashboard output and terminal font-size wiring.
- **Themes go deeper:** one resolved surface map now drives PSReadLine syntax, selection,
  continuation prompt, completion/prediction menus, PowerShell 7 `$PSStyle` formatting and
  file listings, Windows Terminal tab colour, and Bash continued prompts and palette exports.
- **Richer autocomplete:** `zeta` and `Set-ZetaTheme`/`Get-ZetaTheme` completions show theme
  descriptions and active markers; `zeta config get/set` completes keys and values.
- **`zeta theme preview [name]`:** view palette, editor, completion, formatting, file and
  terminal roles; Studio previews editor/completion/feature colours live from the same
  surface map and preserves theme metadata on save; `zeta doctor` reports theme wiring.
- **Theme contrast check:** `zeta doctor` now reports a `Theme contrast` check and
  `zeta theme preview` lists hard-to-read palette pairs with their WCAG contrast ratio and
  minimum (4.5:1 for body text, 3:1 for secondary and accent/status text).
- **Quantised Bash parity:** the generated Bash theme and gradient renderer now honour 256-
  and 16-colour modes, matching PowerShell output; the all-theme block-style parity test
  checks truecolor, 256 and 16-colour modes.
- **Sensor segment parity:** Bash now renders `langs`, `kube`, `aws` and `battery` from the
  same inputs as PowerShell and fits left cells to the same width rules. The all-theme
  layout and block-style parity tests supply matching fixtures for those entries, with
  `ZETA_BATTERY_PERCENT` as a deterministic battery override.
- **Shared config and theme completion data:** one config catalog built from the defaults now
  drives `zeta config` output, config key/value completion and the generated Bash theme; one
  theme metadata and completion-result builder feeds `Get-ZetaThemeList`, `Get-ZetaTheme`,
  `zeta theme ...`, `Set-ZetaTheme -Name`, `Get-ZetaTheme -Name` and `zeta config set theme`.
  A new default key appears in completion automatically.
- **Themed Bash Tab completion:** `zeta` completes commands, subcommands, themes, plugins,
  config keys and values in Git Bash (case-insensitive for config keys and values). Readline
  colours candidates and the matched prefix from the active theme through `LS_COLORS`;
  existing user entries, a user inputrc, and `ZETA_COMP_PREFIX_COLOR` /
  `ZETA_COMP_ITEM_COLOR` are kept. Readline reads `LS_COLORS` at shell start, so a theme
  change shows in the next Bash session; Zeta points `INPUTRC` at a generated file that
  enables completion colours and then includes your own inputrc.

## 2.0.0 — NOVA

The futuristic refresh. Previous look and code are preserved in the `v1.1.0` tag and
`snapshot/v1.1.0` branch.

### New
- **Nova theme (new default):** deep-space palette with gradient pills, ion-cyan to plasma-violet.
- **Gradient rendering:** `gradient` stops on any block cell, plus gradient text for the banner
  and dashboard (truecolor, 256, 16-colour and plain fallbacks). Git Bash compiles the same
  gradient stops and renders the per-character pill in truecolor.
- **Shell integration:** OSC 133 semantic prompt marks (A/B/C/D), OSC 7 and OSC 9;9 working
  directory reporting, OSC 9;4 progress spinner while a command runs, cleared on the next prompt.
- **Desktop notifications:** OSC 777 notification after a command runs at least
  `prompt.notifyThresholdMs` (default 10 s).
- **Clickable directory:** OSC 8 hyperlink on the `dir` segment in live terminals.
- **`zeta dash`:** NOVA orbital command deck with host, shell, theme, path, git, sensor, worker,
  plugin and feature telemetry, plus a latency sparkline. `zeta dash watch` refreshes live;
  `zeta dash json` returns the data.
- **`zeta nova`:** one command to switch on the flagship mode (theme, marks, notifications,
  links, banner, Windows Terminal profile).
- **Startup banner:** compact NOVA banner on interactive shell start; turn it off with
  `zeta config set features.banner false`.
- **Windows Terminal fragment:** now enables prompt marks and scrollbar marks.
- **`Install-ZetaProfile`:** installs the profile marker block after a PowerShell Gallery install.
- **Packaging:** `package.ps1` builds `Zeta.zip`, `Zeta-<version>.zip`, `Zeta.<version>.nupkg`,
  staged Gallery module folder and SHA256 checksums. A tag push runs the release workflow and
  creates a GitHub release; a `PSGALLERY_API_KEY` secret publishes to the PowerShell Gallery.
- **One-line installer:** `irm https://github.com/Bindles/zeta/releases/latest/download/install.ps1 | iex`
  downloads the latest release, verifies its checksum and installs.

### Fixed
- The one-line installer works through `irm ... | iex`, where `$PSScriptRoot` is empty and
  `Join-Path` used to reject an empty path before the bootstrap could start.
- Battery sensor uses the WinForms power-status API instead of a slow CIM query.
- Project language detection uses native filtered file lookups instead of `Get-ChildItem`,
  which could enumerate thousands of files in a parent folder such as `%TEMP%`.
- Gradient stops are parsed once per render instead of once per character.
- `Nova.ps1` is ASCII-only and loads the logo from UTF-8 `nova-logo.txt`, so Windows
  PowerShell 5.1 parses the module correctly without a BOM.
- Home prompt with the admin badge no longer fails the CI test; the tilde check now accepts a
  context badge before the path.
- Windows temp-folder parity test accepts Git Bash reporting either `/tmp` or the MSYS path to
  Windows Temp (GitHub's runner).
- Command duration timing now shares the module-scope start time with the prompt renderer.

## 1.1.0 — Prompt polish
- UTF-8 auto-switch in Windows Terminal for Windows PowerShell 5.1.
- Prompt returned to the host (no ghost `PS>`), single `~` at home, plain ASCII fallback.
- State-coloured git segment, 500 ms duration threshold, `zeta theme next/prev`,
  `zeta config get/set`, `zeta segments`, `zeta` argument completion.

## 1.0.0 — Initial release
- Themes, plugins, Rust sensor, frecency jump, Git Bash bridge, Studio, diagnostics and tests.

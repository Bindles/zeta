# Changelog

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

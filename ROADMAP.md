# Zeta roadmap to 3.0

Status: **planned**. Current release: **v2.1.2 "NOVA"**.

This is the full plan from v2.1.2 to v3.0. It covers parity, speed, access, trust,
workflow tools and the final stable release. It has no promised dates. A milestone ships
when its checks pass and its documentation is current.

Zeta stays a shell layer for PowerShell. It will keep every PowerShell cmdlet, module and
.NET type intact. It will not become a new shell, a terminal emulator or a package
manager.

---

## Where Zeta is today

Shipped in v2.1.2:

- A prompt and shell framework for Windows PowerShell 5.1 and PowerShell 7.
- 20 prompt segments, 8 themes (including the light `polar` theme) and 10 plugins.
- Gradient text and gradient pills in truecolor, 256 and 16 colours.
- Terminal protocols: OSC 133 prompt marks, OSC 7 / OSC 9;9 working directory, OSC 9;4
  progress, OSC 8 links and OSC 777 notifications.
- `zeta dash`, `zeta nova`, `zeta banner`, `zeta theme edit`, `zeta theme preview`,
  `zeta shell bash`, peer tabs, split panes and `zeta doctor`.
- A Rust sensor (`zeta-core`) with no crate dependencies, plus pure-PowerShell fallbacks.
- A one-line installer, zip and `.nupkg` bundles, checksums and a tag-driven release
  workflow.
- 86 checks in `tests/Verify.ps1` on Windows PowerShell 5.1 and PowerShell 7, plus Rust
  unit tests.

Known gaps at the start of this roadmap:

- Git Bash renders 13 of the 20 segments. `psversion`, `jobs`, `admin`, `docker`,
  `history`, `hostname` and `cwd` are PowerShell-only today.
- Startup time was last measured in 1.0.0 (about 661 ms on PowerShell 7 and 1.1 s on
  Windows PowerShell 5.1) and has not been re-measured since.
- PowerShell Gallery publishing is wired in, but it needs the `PSGALLERY_API_KEY` secret.
- There is no accessible plain prompt mode, no interactive TUI and no signed remote
  plugin install.
- Profile migration and full Windows Terminal settings merge are not built yet.

---

## Release rules

Every milestone follows these rules:

1. **Keep PowerShell semantics.** Never wrap `Invoke-Expression`, parse commands or replace
   the host.
2. **Keep both editions green.** Run `tests/Verify.ps1` on Windows PowerShell 5.1 and
   PowerShell 7. No feature lands with a failing check.
3. **Keep the Rust sensor optional.** Every sensor path has a pure-PowerShell fallback.
   `ZETA_NO_CORE=1` must keep working.
4. **No network on prompt render.** Only explicit update, install and plugin commands may
   touch the network.
5. **Measure before you claim.** Put new performance numbers in `docs/MEASURED.md` with the
   host and command.
6. **Update the docs with the code.** README, `CHANGELOG.md`, website, blog and the relevant
   design notes change in the same pull request as the feature.
7. **Keep user state safe.** Config, theme and profile writes stay atomic and keep a backup
   or `-WhatIf` path where they can change existing files.

---

## Milestones

| Milestone | Theme | Main outcome |
|---|---|---|
| **v2.2** | Parity and speed | All 20 segments work in both shells; startup is measured and faster. |
| **v2.3** | Access and trust | Accessible prompt, Gallery install, safe terminal settings and profile migration. |
| **v2.4** | Workflow and integrations | Interactive TUI, optional persistent sidecar, signed plugins and wider terminal support. |
| **v3.0** | Stable release | Frozen contracts, full verification, clean install and launch docs. |

### v2.2 — Parity and speed

Goal: the two shells show the same prompt, and startup has an honest budget.

- **Finish Git Bash segment parity.**
  Add `psversion`, `jobs`, `admin`, `docker`, `history`, `hostname` and `cwd` to the Bash
  prompt. Use the same cache, width and style rules as PowerShell. A missing tool such as
  Docker must hide or simplify the segment, not print an error.
  *Done when:* all 20 segments render in both shells from fixtures, and the visible text
  and non-gradient colour bytes match in the parity checks.
- **Measure and reduce startup time.**
  Measure cold and warm startup to the first prompt on both PowerShell 5.1 and PowerShell
  7. Record the baseline in `docs/MEASURED.md`. Then reduce module import and worker
  warm-up cost, and publish the new numbers.
  *Done when:* the baseline and after numbers are recorded for both editions, and the
  async prompt has no regression.
- **Add prompt budget checks.**
  Add a repeatable check or benchmark report that makes prompt latency and startup
  changes visible in pull requests.
  *Done when:* contributors can run one command to see both numbers on their machine.
- **Document the parity table.**
  Update the README and blog table so users know which segments work in each shell.
  *Done when:* the docs match the tested behaviour.

### v2.3 — Access and trust

Goal: more people can install Zeta safely, read the prompt with a screen reader, and keep
their existing profile.

- **Accessible plain prompt.**
  Add a plain mode (`ZETA_PLAIN=1`) that prints a short, linear prompt with no ANSI, no
  glyph art and no repeated information. Make sure `NO_COLOR`, ASCII glyphs and screen
  readers get a clean output. Document the mode in README and `zeta doctor`.
  *Done when:* checks cover the plain prompt on both editions and the output stays useful
  with a screen reader.
- **PowerShell Gallery publishing.**
  Set `PSGALLERY_API_KEY` in repository secrets and verify `Install-PSResource Zeta` from
  the Gallery. Keep the release workflow clear when the secret is absent.
  *Done when:* a release is available on the Gallery and the install steps are written in
  README and the blog.
- **Optional Windows Terminal settings merge.**
  Add an opt-in command that can merge Zeta's scheme and profile into `settings.json`. It
  must preview the change, keep a backup, support `-WhatIf` and never edit the file by
  default. The existing fragment stays the default path.
  *Done when:* fixture checks cover merge, no-op and rollback cases.
- **Profile migration helper.**
  Detect common prompt and PSReadLine blocks in `$PROFILE`, explain conflicts, and offer an
  opt-in migration for supported settings. Keep a backup and never rewrite a profile
  without confirmation.
  *Done when:* dry-run checks pass on representative profile fixtures for 5.1 and 7.

### v2.4 — Workflow and integrations

Goal: faster daily actions and safe extension beyond the prompt.

- **Full-screen interactive TUI.**
  Add a keyboard-driven screen for fuzzy directory and file jump, git branch switch and
  process selection/kill. Keep the pure data and layout logic testable without a window.
  Record the manual checks that a headless test cannot cover.
  *Done when:* the TUI has automated checks for its data and render layers, a manual check
  list, and a safe cancel path that restores the terminal.
- **Optional persistent sidecar.**
  Let `zeta-core` stay resident over a named pipe to remove repeated process spawn cost.
  Make it opt-in, limit the pipe to the current user, version the protocol and keep the
  one-shot binary and pure-PowerShell fallbacks.
  *Done when:* benchmarks show the gain, a stopped sidecar falls back cleanly, and `zeta
  doctor` reports its state.
- **Signed remote plugins.**
  Add a plugin registry with signature verification and `zeta plugin add <git-url>` pinned
  to a commit. Local plugins stay the default. A failed signature or unpinned URL must fail
  before code is loaded.
  *Done when:* tests cover good signatures, bad signatures, pinned commits and offline
  failures.
- **Bash and zsh prompt export.**
  Extend the generated theme export so Bash and zsh can render the same visible prompt.
  Keep the PowerShell and Bash parity rule.
  *Done when:* exported prompts match the theme fixtures after ANSI stripping.
- **Editor terminal notes and integration.**
  Add setup notes and profile examples for VS Code and JetBrains terminals. Cover the
  shell integration sequences that work today and name what is not supported.
  *Done when:* the guide is tested on real terminals and linked from the README.

### v3.0 — Stable release

Goal: a stable contract and a release we can recommend without caveats.

- **Feature freeze.**
  After v2.4, land only fixes, documentation, accessibility and performance work.
- **Stable contracts.**
  Document the config keys, theme JSON schema, plugin format, plugin permissions and
  `zeta-core` protocol in a new `docs/CONTRACT.md`. Breaking a contract needs a major
  release.
- **Final verification.**
  Run the full checks on PowerShell 5.1 and 7, Rust tests, package checks, release
  workflow dry run, and clean install, upgrade and uninstall on a fresh Windows machine.
- **Launch docs and assets.**
  Refresh screenshots, README, website, blog, `CHANGELOG.md` and `docs/MEASURED.md`.
  Include a short "What changed in 3.0" and migration notes.
- **Release.**
  Tag `v3.0.0`, publish the GitHub release bundles and the Gallery package, and verify the
  one-line installer from a clean machine.

Exit checklist for v3.0:

- [ ] `tests/Verify.ps1` passes on Windows PowerShell 5.1 and PowerShell 7.
- [ ] `cargo test --manifest-path crates/zeta-core/Cargo.toml` passes.
- [ ] Package check and release workflow pass with checksums verified.
- [ ] All shipped themes pass the WCAG AA contrast checks.
- [ ] Bash and PowerShell prompt parity checks pass.
- [ ] Startup and prompt numbers are recorded in `docs/MEASURED.md`.
- [ ] Clean install, upgrade and uninstall are tested.
- [ ] README, website, blog, changelog and `docs/CONTRACT.md` match the release.
- [ ] No open blocker bugs.

---

## After 3.0 and parked ideas

These are not in the 3.0 scope:

- A new shell parser or custom PowerShell syntax. This violates the core design rule.
- A terminal emulator or a tmux-style ConPTY multiplexer. A multiplexer needs real-window
  verification before it can be planned.
- A WASM plugin sandbox. The signed remote plugin path in v2.4 comes first.
- Telemetry or any network call during prompt render.

---

## How to help

Pick an item from the current milestone, open an issue or draft pull request, and say which
milestone it belongs to. Keep one problem per pull request. Add checks for new behaviour and
run them on both PowerShell editions. See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the
commands.

Measurements live in [`docs/MEASURED.md`](docs/MEASURED.md). Shipped changes live in
[`CHANGELOG.md`](CHANGELOG.md).

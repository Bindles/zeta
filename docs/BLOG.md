# I turned my PowerShell into an editor

*A prompt framework with themes, plugins, a Rust sensor, a Bash bridge and a
theme editor. 5.5 ms per prompt on Windows PowerShell 5.1, 3.4 ms on PowerShell 7.*

I use PowerShell all day. I like it. What I did not like was the flat prompt, the
copy-pasted profile, and the small commands I type every day that I had no place
to keep.

`oh-my-zsh` solved this for Bash years ago. PowerShell had the same problem and
no same answer. So I built one: **Zeta**.

Zeta does not replace PowerShell. Every cmdlet, module and .NET type stays. Zeta
adds a prompt, a plugin loader, a directory jump, a terminal theme and a bridge to
Git Bash.

## What the prompt shows

```
╭─ ▸ ~/dev/zeta  ◆ feat/terminal ↑1 +2 ~1 ?3                    ◴ 1.24s 14:03
╰─❯
```

There are 20 segments: directory, git branch and status, language markers,
Kubernetes and AWS context, virtualenv, last exit code, command duration and a
clock. A theme is a JSON file that names the segments, their colours and their
style. Six ship with it, and `zeta theme set nord` takes effect at once.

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

Measured on my machine, width 100, truecolour, no repository in the folder:

| Host | Mode | P50 | P95 |
|---|---|---|---|
| Windows PowerShell 5.1 | async | **5.50 ms** | 10.88 ms |
| Windows PowerShell 5.1 | blocking | 14.61 ms | 49.50 ms |
| PowerShell 7.6.11 | async | **3.38 ms** | 7.03 ms |
| PowerShell 7.6.11 | blocking | 11.73 ms | 22.45 ms |

The asynchronous path is 2.7 times faster on 5.1 and 3.5 times faster on 7. (The
1.0.0 run on PowerShell 7.6.6 measured 4.48 ms and 2.05 ms; both runs are in
`docs/MEASURED.md`.)

Startup is the honest weak point: 661 ms to the first prompt on PowerShell 7 and
about 1.1 s on 5.1. Most of that is module import and the one-time worker
warm-up, not the prompt.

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
matching colour scheme and a profile called `Zeta - <theme>`. It never edits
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
palette and shows the prompt. No Node, no web server module, no network: a raw
listener and a token that guards every save. Save, and both the PowerShell and
the Bash prompt pick up the change without a restart.

## Testing

`tests/Verify.ps1` runs 68 checks with no Pester: theme parsing, colour output,
glyph fallback (including the plain ASCII prompt and the single `~` at home),
layout at narrow widths, git sensor parity between Rust and PowerShell, git
state colour, the frecency index, plugin loading, completion bindings and `zeta`
argument completion, the new `theme next/prev` and `config get/set` commands,
the segment catalogue, the terminal fragment and the doctor. Both parity
comparisons strip ANSI and mask the clock so a minute rollover cannot make them
flake. It passes on Windows PowerShell 5.1 (68/68) and on PowerShell 7 (68/68).

## Install

```powershell
git clone https://github.com/Bindles/zeta
cd zeta
.\install.ps1
```

The installer copies the module to your user module folder, builds the Rust
sensor when `cargo` is present, and adds a marked block to your PowerShell
profile and your `~/.bashrc`. No admin rights.

## What is still missing

- No PowerShell Gallery package yet. You clone, or you copy the folder.
- The Bash half has fewer segments than the PowerShell half.
- Startup is 661 ms on PowerShell 7 and about 1.1 s on 5.1. That is not good.
- CI runs the suites on Windows, but no human has checked how the prompt feels in
  a live Windows Terminal tab yet; the prompt text and encoding switch are verified
  from a process launched with `WT_SESSION` set.

Source, tests and the measured numbers: <https://github.com/Bindles/zeta>.

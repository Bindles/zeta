# Contributing to Zeta

Thanks for helping improve Zeta. Bug reports, fixes, themes and small focused features are welcome.

## Report a bug

- Use the bug report issue form.
- Include your PowerShell version, Windows version, terminal and glyph mode.
- Include the smallest config or command that shows the problem.
- Run `zeta doctor` and paste the relevant output if you can.
- Remove tokens, private paths and other sensitive data before you post.

## Propose a change

- Open one pull request for one problem. Keep unrelated cleanup in a separate pull request.
- Add or update a check in `tests/Verify.ps1` when behaviour changes.
- Run the tests on both PowerShell 7 and Windows PowerShell 5.1:
  ```powershell
  pwsh -NoProfile -File tests/Verify.ps1
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Verify.ps1
  ```
- When the Rust sensor changes, also run:
  ```powershell
  cargo test --manifest-path crates/zeta-core/Cargo.toml
  ```
- Keep the public behaviour of every PowerShell cmdlet and the generated Bash prompt in sync when a change affects both.
- Do not commit build output, personal config or generated theme files.

## Issues and pull requests

- Search existing issues and pull requests before opening a new one.
- Describe what changed and why in the pull request body.
- Answer review comments in the pull request.
- Be kind and follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Security

Do not report security problems in a public issue. Follow [SECURITY.md](SECURITY.md).

## License

By contributing, you agree that your contribution is licensed under the MIT License in [LICENSE](LICENSE).

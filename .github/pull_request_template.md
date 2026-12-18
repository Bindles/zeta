## What changed and why

<!-- Describe the problem and the change. Link the issue if one exists. -->

## Checks

- [ ] `./tests/Verify.ps1` passes on PowerShell 7
- [ ] `./tests/Verify.ps1` passes on Windows PowerShell 5.1
- [ ] `cargo test --manifest-path crates/zeta-core/Cargo.toml` passes when the Rust sensor changed
- [ ] I updated the docs or CHANGELOG when user-visible behaviour changed
- [ ] I removed private data, tokens and generated files from the diff

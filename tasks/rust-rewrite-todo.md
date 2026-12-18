# Rust Rewrite Tasks

- [ ] Record baseline startup/apply timings and current release behavior.
- [x] Install and pin the Rust Windows toolchain.
- [x] Implement Rust theme/package loading and preference persistence.
- [x] Implement the native picker and tray shell, including daily random theme.
- [x] Port integrations with fixture-based apply/restore parity tests.
- [x] Replace the PowerShell/C# runtime path (rollback: the v1.3.2 release).
- [ ] Build, test, package, publish, install, and manually smoke-test the new release.

## Checkpoints

- [ ] Core parser/preferences tests pass before UI port.
- [ ] Native picker can browse/search/apply/restore in the sandbox.
- [ ] Full parse/themes/apply-restore suite passes before release.

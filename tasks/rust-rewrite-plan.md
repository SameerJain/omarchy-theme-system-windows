# Rust Rewrite Plan

## Goal

Replace the PowerShell/WPF picker and C# tray launcher with a native Rust
Windows application while preserving the current theme package format,
integrations, daily random theme, update flow, and sandboxed apply/restore
guarantees.

The existing `tasks/plan.md` is an older incomplete project plan and remains
untouched.

## Acceptance criteria

- The Rust app starts materially faster than the current picker on this machine.
- The picker visibly includes and persists the daily-random setting.
- Theme discovery, search, previews, app detection, apply, restore, tray menu,
  startup registration, update, and uninstall retain their current behavior.
- All existing themes and integrations pass equivalent parse and sandboxed
  apply/restore tests; no real profile is modified by tests.
- A versioned Windows release is built, checksummed, published, and installed
  on this machine.

## Phases

1. Baseline: capture current behavior and startup/apply timings; install Rust
   toolchain; keep v1.3.2 available as rollback.
2. Core: Rust theme/package parsing, preferences, Windows paths, process and
   registry helpers, and a testable apply/restore boundary.
3. UI/tray: native picker, previews/search, app toggles, daily setting, tray
   menu, startup, update, and uninstall.
4. Integrations: port each integration in dependency order, with fixture tests;
   retain backups and closed-app safeguards.
5. Release: build/package, run the full test matrix, review the diff, publish a
   new version, and update this machine.

## Risks

| Risk | Mitigation |
| --- | --- |
| A rewrite changes a user's look or restore data | Keep the current applier until Rust passes fixture parity; never test on the real profile |
| Windows UI/registry behavior differs | Test on this machine and keep the v1.3.2 rollback copy |
| Rust dependency/toolchain setup delays the build | Use a small native Windows stack and avoid unnecessary runtime dependencies |

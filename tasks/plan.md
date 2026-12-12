# Implementation Plan: Omarchy Theme System for Windows

## Overview

Consolidate the current Windows theming project around Omarchy's
self-contained theme model, redesign the picker, broaden safe integrations,
and publish a clean public release.

## Task List

### Phase 1: Public foundation

- [ ] Reconcile the local release checkout with the public GitHub repository.
- [ ] Remove remaining personal-only assumptions and document local baseline
      setup.
- [x] Rename the repository and user-facing branding to Omarchy Theme System for Windows.

### Phase 2: Theme model

- [ ] Define one semantic theme package shape with mode, palette, preview,
      wallpapers, and optional app overrides.
- [ ] Migrate the existing 24 themes without changing their rendered colors.
- [ ] Add validation for theme packages and generated app files.

### Checkpoint: Theme foundation

- [ ] All 24 themes validate.
- [ ] PowerShell scripts parse under Windows PowerShell 5.1.
- [ ] Apply/restore behavior remains idempotent on the current machine.

### Phase 3: Picker UI

- [ ] Redesign the WPF picker around preview cards, search/filter, semantic
      palette data, and capability status.
- [ ] Keep `Ctrl+Alt+O` and make launch behavior portable.
- [ ] Add explicit warnings for skipped, unsupported, admin-only, and plugin
      integrations.

### Phase 4: Common integrations

- [ ] Add only stable local integrations for common terminals, editors,
      launchers, browsers, shells, bars, and developer tools.
- [ ] Add detected-but-not-installed app entries so users can see available
      support without requiring the author to install every app.
- [ ] Keep invasive integrations opt-in and preserve backups.

### Phase 5: Discord extension

- [ ] Prototype an optional Vencord plugin that consumes the semantic palette
      and maps it to Discord CSS variables.
- [ ] Keep it separate from the safe default path and document update/ToS risk.

### Phase 6: Release

- [ ] Add screenshots or preview assets if they can be generated locally.
- [ ] Run audit, review, parse checks, focused tests, and shortcut verification.
- [ ] Re-push the clean public repository and verify the remote branch.

## Risks and Mitigations

| Risk | Impact | Mitigation |
| --- | --- | --- |
| App settings change across versions | Medium | Capability detection, backups, and skip with a message |
| Discord client plugins break on updates | High | Separate opt-in plugin and clear warning |
| Public clone lacks restore state | Medium | Ignore local snapshots and fail with a clear restore message |
| Theme migration changes colors | High | Compare generated outputs before and after migration |

## Verification

- PowerShell parser checks for picker, applier, and tests.
- JSON parse and theme-count validation.
- `git diff --check` and public-file allowlist scan.
- Live shortcut/UI check where the Windows desktop permits it.

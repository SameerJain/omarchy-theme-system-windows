# Omarchy Theme System for Windows

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

Windows users who want one Omarchy-inspired theme choice applied consistently
across their desktop, developer tools, browsers, bars, and common apps.

## Product Purpose

A desktop theme system with a graphical picker, reversible application changes,
and an updater. Success means choosing a theme feels like Omarchy: preview it,
scroll through themes horizontally, apply it once, and get a coherent desktop.

## Positioning

It brings Omarchy's semantic, per-app theme packaging to Windows without
requiring a Linux desktop or a heavyweight runtime.

## Operating Context

The picker is opened from the desktop shortcut with Ctrl+Alt+O. Themes are
applied to detected apps and skipped integrations are explained.

## Capabilities and Constraints

The current implementation is PowerShell/WPF and supports Windows-native,
terminal, editor, browser, launcher, shell, bar, and developer-tool themes.
Some apps expose only dark mode or require an opt-in client plugin. Local
restore snapshots remain machine-specific.

## Brand Commitments

The public name is Omarchy Theme System for Windows. The picker should feel
like Omarchy's own theme browser: visual, direct, preview-led, and practical.

## Evidence on Hand

The repository contains 24 themes, Omarchy palette files, wallpapers, icons,
and per-app integrations. Omarchy's public theming documentation is the
reference for semantic palettes, previews, and app-specific theme files.

## Product Principles

- Preview before applying.
- One semantic palette, many app outputs.
- Never claim support where an app exposes no safe setting.
- Preserve user files and make restore explicit.
- Prefer a small portable app over a fragile system patcher.

## Accessibility & Inclusion

Keyboard launching and keyboard navigation remain supported. Contrast and
legibility must be checked for every theme, including light palettes.

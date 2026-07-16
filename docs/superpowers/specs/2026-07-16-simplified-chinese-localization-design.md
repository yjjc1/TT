# Simplified Chinese Localization

**Date:** 2026-07-16  
**Status:** Approved

## Goal

Add a complete Simplified Chinese localization to MacWake. On a Mac whose preferred language is Simplified Chinese, the application should display Chinese automatically. English and Turkish remain available, and unsupported languages continue to fall back to English.

## Scope

Localize user-visible text in:

- Main menu panel and all tabs
- Settings and advanced controls
- First-run onboarding
- Dynamic Island and Notch Shelf
- Desktop and WidgetKit widgets
- Notifications, warnings, and status messages
- App Shortcuts titles, parameters, and dialogs where the current build path supports localization

README files, website content, release notes, and command-line output are outside this change.

## Approach

Keep the repository's existing `Localizable.strings` architecture.

1. Add `Resources/zh-Hans.lproj/Localizable.strings` containing Simplified Chinese values for the complete user-facing key set.
2. Preserve existing English source strings as localization keys to avoid a broad source migration.
3. Convert user-visible strings that bypass localization into the project's existing SwiftUI or `String(localized:)` localization path.
4. Add `zh-Hans` to explicit application localization metadata used by the hand-built app bundle. Resource-copy loops already copy every `Resources/*.lproj` directory into the main app and widget bundles.
5. Do not change battery tracking, charging control, helper, analytics, or other business behavior.

String Catalog migration is intentionally excluded because it would add unrelated build-system churn. Adding only a Chinese string table without auditing source usage is also rejected because some dynamic and directly constructed strings would remain English.

## Translation Rules

- Use concise Mainland Chinese macOS terminology.
- Keep product and platform names such as MacWake, macOS, Dynamic Island, Widget, CPU, RAM, RPM, USB-C, MagSafe, Apple Music, Spotify, and JARVIS recognizable where translating them would reduce clarity.
- Preserve all printf placeholders, argument indexes, percent escaping, symbols, and units exactly as required by the source call.
- Prefer natural interface wording over literal translation.
- Keep safety warnings explicit, especially charging, temperature, fan-control, cleaning-mode, and calibration messages.
- Do not translate internal identifiers, analytics event names, file paths, executable names, or CLI commands.

## System Language Behavior

- The bundle development language remains English.
- `zh-Hans` is declared as a supported localization.
- macOS selects Simplified Chinese automatically when it is the user's preferred supported language.
- Users can override the language through macOS per-application language settings.
- No custom in-app language selector or new preference storage is introduced.

## Validation

Validation must cover:

- Parse every `.strings` file with `plutil -lint`.
- Compare Chinese keys against the complete existing user-facing key set and report missing or duplicate keys.
- Check that format placeholders in Chinese match the English/source definitions.
- Search Swift sources for remaining user-visible literals that bypass localization and resolve in-scope findings.
- Build the Swift package successfully.
- Build or assemble the application far enough to confirm `zh-Hans.lproj` is copied into both the main app and WidgetKit extension when the local signing environment permits it.
- Inspect representative views or the running app in Simplified Chinese when practical: onboarding, main tabs, settings, Dynamic Island, widget, and at least one notification/status path.

## Completion Criteria

The work is complete when:

- Simplified Chinese appears automatically under a Simplified Chinese macOS language preference.
- The agreed application surfaces no longer show avoidable English interface text.
- English and Turkish behavior is preserved.
- Localization files pass syntax, key, and placeholder checks.
- The project compiles without localization-related errors.

## Non-Goals

- Translating project documentation, website pages, store listing, or release notes
- Translating CLI output
- Adding Traditional Chinese
- Adding an in-app language switcher
- Refactoring unrelated UI or application logic

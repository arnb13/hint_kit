# Changelog

## 2.0.0

- **Breaking:** built on [`material_ui`](https://pub.dev/packages/material_ui) instead of the deprecated `package:flutter/material.dart`. Requires Flutter 3.47 and Dart 3.13.
- To migrate, move your app to `material_ui` first (`dart fix --apply --code=migrate_design_widgets`). Otherwise stay on 1.x.
- Fixed crashes when tour steps or hints are swapped, replaced or disabled in a rebuild.
- Fixed taps passing through a blurred scrim, and tour shortcuts stealing keys from text fields and buttons.
- Fixed about 20 smaller tour, hint, queue and beacon bugs.
- Starting a tour now cancels one already running, and step cards take keyboard focus unless `passthrough`.

## 1.3.1

- Fixed crashes when a `HintTarget` mounts mid-tour: inside a scroll view, or in a tour with no declared length ([#1](https://github.com/arnb13/hint_kit/issues/1)).
- Fixed a crash on Flutter < 3.47 when a `Hint` or `HintTarget` that never showed is disposed.
- No API changes. A step whose target mounts while it is active now appears one frame later, so a widget test may need one more `pump`.

## 1.3.0

- Bubbles are spoken as semantic live regions, replacing the `SemanticsService.announce` call Android deprecates.
- Fixed `HintRegistry.resetShowOnce` doing nothing to a hint that is already on screen.
- A hint re-reads its `showOnce` flag when the key changes.
- No API changes. Tests that asserted an announcement should assert `isLiveRegion` on the bubble instead.

## 1.2.1

- Documented conditional steps, step timeouts and the two storage wires in the README.
- Linked the API reference from the README and pubspec.

## 1.2.0

- Warns in debug when persistence is wired for hints but not tours, or the reverse.
- Grouped the API reference into Hints, Tours, Theming and Advanced.
- Split the example into one file per feature.

## 1.1.1

- Updated README documentation.

## 1.1.0

- Added `HintTarget(enabled: false)` for conditional tour steps.
- Added `TourScope.stepTimeout` and `onStepUnavailable` for unavailable steps.
- Removed generated `lib/generated/assets.dart`.
- Updated README with troubleshooting and conditional-step documentation.

## 1.0.0

- Stable 1.x API; no API changes from 0.1.0.
- Added updated README with screenshots, features, installation, and requirements.
- Fixed image URLs for pub.dev.

## 0.1.0

### Hints

- Added `Hint` with tap, long-press, hover, focus, appear, and manual triggers.
- Supports **disabled widgets**.
- Added `HintController` for programmatic control.
- Added interactive custom content.
- Added app-wide exclusivity and show/dismiss callbacks.
- Uses `OverlayPortal` and target tracking.

### Tours

- Added `TourScope`, `TourController`, and `HintTarget`.
- Supports tours across routes.
- Added spotlight shapes, pulse, blur, and hit-test passthrough.
- Added customizable step cards and keyboard controls.
- Added `TourStorage` and resumable tours.
- Added `beforeShow`, `enabled`, and step timeout support.

### Theming & UI

- Added `HintThemeData` and 10 presets.
- Added custom transitions and arrows.
- Added localization with `TourLabels`.
- Added `Hint.showOnce`.
- Added `HintQueue`.
- Added `Beacon`.
- Added desktop/web support including right-click and pointer-following hints.

### Developer tools

- Added `HintObserver` and analytics events.
- Added `CallbackTourStorage`.
- Added `resolvePlacement`.
- Added `package:hint_kit/testing.dart` with test helpers.
- Added GitHub Actions CI and example deployment.

### Fixes

- Applied `transitionCurve` correctly.
- Added `triangle` and `curved` arrow shapes.
- Improved spotlight movement and placement handling.

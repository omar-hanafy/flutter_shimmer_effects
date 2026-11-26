# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] - 2026-11-26

- Apply updated periods, bounce settings and finite loop counts to running shimmers.
- Honor reduced motion and playback controls when restarting a shimmer, and keep a reset shimmer paused.
- Reverse loading cross-fades cleanly during rapid toggles. Enabling reduced motion settles the fade immediately and preserves the current child's size and state.
- Resolve default skeleton colors from the nearest Material theme in apps using Flutter's SDK widgets or the standalone `material_ui` package.

## [1.0.0] - 2026-01-16
- Initial release.
- Added Shimmer, ShimmerLoading, ShimmerController.
- Added pre-built skeleton widgets.

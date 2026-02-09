# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/).

## [0.1.0] - 2026-02-09

### Added
- Initial release wrapping Clay v0.14
- Context management (`Context.init`, `Context.initWithAllocator`, `Context.initWithBuffer`)
- Scope-guard element declaration (`open`/`close` with defer)
- Conditional element pattern (`openElement`/`closeElement`)
- Text elements (comptime `text` and runtime `textDynamic`)
- Config helpers: `Id`, `Sizing`, `Padding`, `CornerRadius`, `Color`, `Border`
- Geometry helpers: `dimensions`, `vector2`
- Generic callback trampolines for `setMeasureTextFunction` and `onHover`
- Render command safe iteration (slice + iterator)
- Multi-context support (`makeCurrent`, `withCurrent`)
- Internal symbol isolation with compile-time guards
- Build options: `clay_wasm`, `clay_disable_culling`, `clay_disable_simd`
- Auto-detection of WASM and SIMD targets
- Hello world example (`zig build run-example`)

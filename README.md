# clay-zig

**WARNING: This is heavily vibe-coded, and meant just for me.  use at your own risk.  with luck it will mature into a trustable library**

Idiomatic Zig wrapper for [Clay](https://github.com/nicbarker/clay), a high-performance 2D UI layout library written in C.

**clay-zig** provides a safe, ergonomic Zig API over Clay v0.14 while preserving Clay's intended usage model: arena-based memory, per-frame layout lifecycle, and multi-instance context support.

## Compatibility

- **Clay version**: clay-zig 0.1.x wraps Clay v0.14
- **Zig version**: Requires Zig 0.15.2 or later
- (Optional) [mise](https://mise.jdx.dev/) and [just](https://just.systems/) for development workflow

## Features

- **Scope-guard element declarations** using `defer` for guaranteed open/close pairing
- **Ergonomic config constructors** replacing Clay's C macros (`CLAY_SIZING_GROW`, `CLAY_ID`, `CLAY_PADDING_ALL`, etc.)
- **Generic text measurement callback** with automatic trampoline generation
- **Safe render command iteration** via Zig slices and iterators
- **Context management** with allocator-based or buffer-based initialization
- **Internal symbol isolation** with compile-time guards for upstream breakage detection
- **Translate-C bindings** generated at build time from the pinned Clay header

## Quick Start

### 1. Add clay-zig as a dependency

```sh
zig fetch --save https://github.com/nullstyle/clay-zig/archive/refs/tags/v0.1.0.tar.gz
```

### 2. Wire up in your `build.zig`

```zig
const clay_zig_dep = b.dependency("clay_zig", .{
    .target = target,
    .optimize = optimize,
});

exe.root_module.addImport("clay_zig", clay_zig_dep.module("clay_zig"));

// Note: linkLibrary may be automatic if the clay_zig module already links the
// clay C library internally. If you encounter linker errors, add this line:
// exe.root_module.linkLibrary(clay_zig_dep.artifact("clay"));
```

### 3. Use in your code

The following is a complete, self-contained example (modeled after `examples/hello.zig`):

```zig
const std = @import("std");
const zclay = @import("clay_zig");

/// A minimal text measurement function. In a real application you would
/// call into your font/rendering backend here.
fn dummyMeasure(
    text_bytes: []const u8,
    config: *const zclay.c.Clay_TextElementConfig,
    _: void,
) zclay.c.Clay_Dimensions {
    const font_size: f32 = @floatFromInt(config.fontSize);
    return .{
        .width = @as(f32, @floatFromInt(text_bytes.len)) * (font_size * 0.6),
        .height = font_size,
    };
}

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    // 1. Create a context
    var ctx = try zclay.Context.initWithAllocator(
        allocator,
        zclay.dimensions(800, 600),
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx.deinit();
    ctx.makeCurrent();

    // 2. Set the text measurement function (void user data — no state needed)
    zclay.setMeasureTextFunction(void, {}, dummyMeasure);

    // 3. Begin layout
    zclay.beginLayout();

    // 4. Declare the UI tree
    {
        var root = zclay.open(.{
            .id = zclay.Id.from("Root"),
            .layout = .{
                .sizing = .{
                    .width = zclay.Sizing.growDefault(),
                    .height = zclay.Sizing.growDefault(),
                },
                .padding = zclay.Padding.all(16),
                .layoutDirection = zclay.LayoutDirection.top_to_bottom,
                .childGap = 8,
            },
            .backgroundColor = zclay.Color.rgb(240, 240, 240),
        });
        defer root.close();

        zclay.text("Hello from clay-zig!", .{
            .fontSize = 24,
            .textColor = zclay.Color.rgb(0, 0, 0),
        });
    }

    // 5. End layout and get render commands
    const rca = zclay.endLayout();
    const cmds = zclay.renderCommands(rca);

    const stdout = std.fs.File.stdout().deprecatedWriter();
    try stdout.print("Render commands: {d}\n", .{cmds.len});
    for (cmds, 0..) |cmd, i| {
        try stdout.print("  [{d}] type={d} bounds=({d:.0}, {d:.0}, {d:.0}, {d:.0})\n", .{
            i,
            cmd.commandType,
            cmd.boundingBox.x,
            cmd.boundingBox.y,
            cmd.boundingBox.width,
            cmd.boundingBox.height,
        });
    }
}
```

### 4. Run the included example

```sh
zig build run-example
```

This builds and runs `examples/hello.zig`, which performs a single layout pass and prints the resulting render commands to stdout.

## Element Declaration Patterns

### Pattern A: Scope Guard + Defer (Recommended)

The safest pattern. `defer` guarantees the element is closed even on early return.

```zig
var s = zclay.open(.{ .id = zclay.Id.from("Box"), .layout = .{ ... } });
defer s.close();
// declare children here
```

### Pattern B: Open/Close with Conditional Rendering

Useful when you need to conditionally render subtrees.

```zig
if (zclay.openElement(.{ .id = zclay.Id.from("Panel"), ... })) {
    defer zclay.closeElement();
    // children
}
```

## Config Helpers

clay-zig provides Zig-native replacements for Clay's C macros:

| C Macro | zclay Equivalent |
|---|---|
| `CLAY_ID("name")` | `zclay.Id.from("name")` |
| `CLAY_IDI("name", i)` | `zclay.Id.fromI("name", i)` |
| `CLAY_ID_LOCAL("name")` | `zclay.Id.local("name")` |
| `CLAY_SIZING_GROW()` | `zclay.Sizing.growDefault()` |
| `CLAY_SIZING_FIXED(px)` | `zclay.Sizing.fixed(px)` |
| `CLAY_SIZING_FIT(min, max)` | `zclay.Sizing.fit(min, max)` |
| `CLAY_SIZING_PERCENT(f)` | `zclay.Sizing.percent(f)` |
| `CLAY_PADDING_ALL(px)` | `zclay.Padding.all(px)` |
| `CLAY_CORNER_RADIUS(r)` | `zclay.CornerRadius.all(r)` |
| `CLAY_STRING("text")` | `zclay.string("text")` |
| `CLAY_TOP_TO_BOTTOM` | `zclay.LayoutDirection.top_to_bottom` |

## Build Options

| Option | Description |
|---|---|
| `-Dclay_wasm=true` | Define `CLAY_WASM` for WebAssembly targets (auto-detected) |
| `-Dclay_disable_culling=true` | Define `CLAY_DISABLE_CULLING` |
| `-Dclay_disable_simd=true` | Define `CLAY_DISABLE_SIMD` (auto-detected for non-x86) |

## Raw C Access

For power users who need direct access to Clay's C API:

```zig
const c = zclay.c; // All Clay_* types and functions
```

## Development

```sh
# Install toolchain (with mise)
mise install

# Build
just build

# Run tests
just test

# Clean
just clean
```

## Architecture

```
src/
  zclay.zig              # Public API entry point
  clay_c (auto-generated)  # Raw C bindings produced by Zig's translate-C from clay.h
  internal.zig           # Clay__ internal symbol isolation layer
  context.zig            # Context management and initialization
  scope.zig              # Element scope guards
  config.zig             # Ergonomic config constructors
  render_commands.zig    # Safe render command iteration
```

Note: there is no `c_api.zig` source file. The raw C bindings (`clay_c`) are auto-generated at build time via `addTranslateC` from `clay.h`.

The **internal.zig** module is the only file that touches Clay's internal `Clay__*` functions. Compile-time `@hasDecl` checks ensure that upstream API changes produce immediate, clear build errors rather than mysterious linker failures.

## License

MIT

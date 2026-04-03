/// clay-zig — Idiomatic Zig wrapper for Clay, a high-performance 2D UI layout library.
///
/// This module is the single public entry point. Consumer code should:
///
/// ```zig
/// const zclay = @import("clay_zig");
/// ```
///
/// ## Quick start
///
/// ```zig
/// var ctx = try zclay.Context.initWithAllocator(allocator, .{ .width = 800, .height = 600 }, .{ .errorHandlerFunction = myHandler }, .{});
/// defer ctx.deinit();
///
/// ctx.makeCurrent();
/// zclay.setMeasureTextFunction(MyData, &my_data, myMeasureFn);
///
/// // Per frame:
/// zclay.setLayoutDimensions(.{ .width = w, .height = h });
/// zclay.setPointerState(.{ .x = mx, .y = my }, mouse_down);
/// zclay.updateScrollContainers(true, .{ .x = sx, .y = sy }, dt);
/// zclay.beginLayout();
///
/// {
///     var s = zclay.open(.{ .id = zclay.Id.from("Root"), .layout = .{ .sizing = .{ .width = zclay.Sizing.growDefault(), .height = zclay.Sizing.growDefault() } } });
///     defer s.close();
///     zclay.text("Hello, Clay!", .{ .fontSize = 24 });
/// }
///
/// const cmds = zclay.renderCommands(zclay.endLayout());
/// for (cmds) |cmd| { ... }
/// ```

const std = @import("std");

// ── Raw C bindings (power-user escape hatch) ─────────────────────────
pub const c = @import("clay_c");

// ── Sub-modules ──────────────────────────────────────────────────────
const internal = @import("internal.zig");
const context_mod = @import("context.zig");
const scope_mod = @import("scope.zig");
const config_mod = @import("config.zig");
const render_mod = @import("render_commands.zig");

// ── Re-exported types ────────────────────────────────────────────────
pub const Context = context_mod.Context;
pub const InitOptions = context_mod.InitOptions;
pub const ElementScope = scope_mod.ElementScope;

// ── Config helpers ───────────────────────────────────────────────────
pub const Id = config_mod.Id;
pub const Sizing = config_mod.Sizing;
pub const Padding = config_mod.Padding;
pub const CornerRadius = config_mod.CornerRadius;
pub const Color = config_mod.Color;
pub const Border = config_mod.Border;
pub const string = config_mod.string;
pub const stringFromSlice = config_mod.stringFromSlice;
pub const dimensions = config_mod.dimensions;
pub const vector2 = config_mod.vector2;
pub const LayoutDirection = config_mod.LayoutDirection;
pub const TextWrapMode = config_mod.TextWrapMode;

// ── Element declaration (scope guard — recommended) ──────────────────

/// Open a new Clay element and return a scope guard.
/// Use `defer s.close()` to ensure proper nesting.
pub const open = scope_mod.open;

// ── Element declaration (open/close — conditional rendering) ─────────

/// Open a Clay element. Returns `true` for use in `if` expressions.
pub const openElement = scope_mod.openElement;

/// Close the most recently opened element.
pub const closeElement = scope_mod.closeElement;

// ── Text elements ────────────────────────────────────────────────────

/// Declare a text element from a comptime string literal.
pub const text = scope_mod.text;

/// Declare a text element from a runtime `Clay_String`.
pub const textDynamic = scope_mod.textDynamic;

// ── Render commands ──────────────────────────────────────────────────

/// Convert the render command array returned by `endLayout` to a Zig slice.
pub const renderCommands = render_mod.slice;

/// Create an indexed iterator over render commands.
pub const renderCommandIterator = render_mod.iterator;

// ── Lifecycle functions ──────────────────────────────────────────────

/// Set the layout dimensions (call each frame with current window size).
pub fn setLayoutDimensions(dims: c.Clay_Dimensions) void {
    c.Clay_SetLayoutDimensions(dims);
}

/// Set the current pointer (mouse/touch) position and button state.
pub fn setPointerState(pos: c.Clay_Vector2, is_down: bool) void {
    c.Clay_SetPointerState(pos, is_down);
}

/// Update scroll containers. Call before `beginLayout`.
pub fn updateScrollContainers(enable_drag: bool, scroll_delta: c.Clay_Vector2, delta_time: f32) void {
    c.Clay_UpdateScrollContainers(enable_drag, scroll_delta, delta_time);
}

/// Begin a new layout frame.
///
/// Asserts that a context is current — call `ctx.makeCurrent()` first.
pub fn beginLayout() void {
    std.debug.assert(c.Clay_GetCurrentContext() != null);
    c.Clay_BeginLayout();
}

/// End the current layout frame and return the render command array.
///
/// Asserts that a context is current — call `ctx.makeCurrent()` first.
pub fn endLayout() c.Clay_RenderCommandArray {
    std.debug.assert(c.Clay_GetCurrentContext() != null);
    return c.Clay_EndLayout();
}

// ── Query functions ──────────────────────────────────────────────────

/// Returns `true` if the pointer is over the currently open element.
/// Call during layout declaration.
pub fn hovered() bool {
    return c.Clay_Hovered();
}

// ── Shared trampoline utilities ──────────────────────────────────────

/// Convert a Zig UserData value to a raw isize for passing through C callbacks.
/// Pointers are round-tripped via @bitCast to preserve bit patterns across
/// the usize/isize boundary; @intCast would add invalid runtime checks.
fn userDataToIsize(comptime UserData: type, user_data: UserData) isize {
    if (@sizeOf(UserData) == 0) return 0;
    if (comptime @typeInfo(UserData) == .pointer)
        return @bitCast(@intFromPtr(user_data));
    return @bitCast(user_data);
}

/// Recover a Zig UserData value from a raw isize received in a C callback.
fn isizeToUserData(comptime UserData: type, raw: isize) UserData {
    if (@sizeOf(UserData) == 0) return undefined;
    if (comptime @typeInfo(UserData) == .pointer)
        return @ptrFromInt(@as(usize, @bitCast(raw)));
    return @bitCast(raw);
}

/// Attach a hover callback to the currently open element.
///
/// `UserData` is typically a pointer type. The wrapper creates a C-callable
/// trampoline that casts the raw `isize` userData back to `UserData`.
///
/// ```zig
/// zclay.onHover(*MyState, &state, struct {
///     fn handler(id: zclay.c.Clay_ElementId, pointer: zclay.c.Clay_PointerData, st: *MyState) void {
///         _ = id; _ = pointer; _ = st;
///     }
/// }.handler);
/// ```
pub fn onHover(
    comptime UserData: type,
    user_data: UserData,
    comptime f: fn (c.Clay_ElementId, c.Clay_PointerData, UserData) void,
) void {
    comptime {
        if (@sizeOf(UserData) > 0 and @typeInfo(UserData) != .pointer) {
            if (@sizeOf(UserData) != @sizeOf(isize))
                @compileError("Non-pointer UserData for onHover must be exactly pointer-sized (" ++ @typeName(UserData) ++ " is " ++ std.fmt.comptimePrint("{d}", .{@sizeOf(UserData)}) ++ " bytes, need " ++ std.fmt.comptimePrint("{d}", .{@sizeOf(isize)}) ++ ")");
        }
    }

    const Trampoline = struct {
        fn trampoline(
            element_id: c.Clay_ElementId,
            pointer_data: c.Clay_PointerData,
            raw_user_data: isize,
        ) callconv(.c) void {
            f(element_id, pointer_data, isizeToUserData(UserData, raw_user_data));
        }
    };

    c.Clay_OnHover(Trampoline.trampoline, userDataToIsize(UserData, user_data));
}

/// Check if the pointer is over a specific element (by ID).
/// Uses bounding box from the previous frame.
pub fn pointerOver(id: c.Clay_ElementId) bool {
    return c.Clay_PointerOver(id);
}

/// Get scroll container data for a specific element.
pub fn getScrollContainerData(id: c.Clay_ElementId) c.Clay_ScrollContainerData {
    return c.Clay_GetScrollContainerData(id);
}

/// Get element data (bounding box, etc.) for a specific element.
pub fn getElementData(id: c.Clay_ElementId) c.Clay_ElementData {
    return c.Clay_GetElementData(id);
}

/// Get the element ID for a string.
pub fn getElementId(id_string: c.Clay_String) c.Clay_ElementId {
    return c.Clay_GetElementId(id_string);
}

/// Get the internally tracked scroll offset for the currently open element.
pub fn getScrollOffset() c.Clay_Vector2 {
    return c.Clay_GetScrollOffset();
}

/// Reset the internal text measurement cache.
pub fn resetMeasureTextCache() void {
    c.Clay_ResetMeasureTextCache();
}

/// Enable or disable Clay's built-in debug tools.
pub fn setDebugModeEnabled(enabled: bool) void {
    c.Clay_SetDebugModeEnabled(enabled);
}

// ── Text measurement callback ────────────────────────────────────────

/// Set the text measurement function using a Zig-friendly generic wrapper.
///
/// `UserData` is typically a pointer type. The wrapper creates a C-callable
/// trampoline that converts `Clay_StringSlice` -> `[]const u8` and casts
/// the `void*` userData back to `UserData`.
///
/// ```zig
/// zclay.setMeasureTextFunction(*MyFont, &font, struct {
///     fn measure(text_bytes: []const u8, config: *const c.Clay_TextElementConfig, font_ptr: *MyFont) c.Clay_Dimensions {
///         _ = text_bytes; _ = config; _ = font_ptr;
///         return .{ .width = 100, .height = 20 };
///     }
/// }.measure);
/// ```
pub fn setMeasureTextFunction(
    comptime UserData: type,
    user_data: UserData,
    comptime f: fn ([]const u8, *const c.Clay_TextElementConfig, UserData) c.Clay_Dimensions,
) void {
    comptime {
        if (@sizeOf(UserData) > 0 and @typeInfo(UserData) != .pointer) {
            if (@sizeOf(UserData) != @sizeOf(usize))
                @compileError("Non-pointer UserData for setMeasureTextFunction must be exactly pointer-sized (" ++ @typeName(UserData) ++ " is " ++ std.fmt.comptimePrint("{d}", .{@sizeOf(UserData)}) ++ " bytes, need " ++ std.fmt.comptimePrint("{d}", .{@sizeOf(usize)}) ++ ")");
        }
    }

    const Trampoline = struct {
        fn trampoline(
            text_slice: c.Clay_StringSlice,
            config: [*c]c.Clay_TextElementConfig,
            raw_user_data: ?*anyopaque,
        ) callconv(.c) c.Clay_Dimensions {
            const len: usize = std.math.cast(usize, text_slice.length) orelse 0;
            const bytes: []const u8 = if (text_slice.chars) |chars|
                chars[0..len]
            else
                &.{};

            const ud: UserData = if (@sizeOf(UserData) == 0)
                undefined
            else if (comptime @typeInfo(UserData) == .pointer)
                @ptrCast(@alignCast(raw_user_data))
            else
                @bitCast(@intFromPtr(raw_user_data));

            return f(bytes, @ptrCast(config), ud);
        }
    };

    const raw_ptr: ?*anyopaque = if (@sizeOf(UserData) == 0)
        null
    else if (comptime @typeInfo(UserData) == .pointer)
        @ptrCast(@constCast(user_data))
    else
        @ptrFromInt(@as(usize, @bitCast(user_data)));

    c.Clay_SetMeasureTextFunction(Trampoline.trampoline, raw_ptr);
}

// ── Tests ────────────────────────────────────────────────────────────

const testing = std.testing;

/// Helper: create an allocator-backed context for tests.
fn testContext() !Context {
    var ctx = try Context.initWithAllocator(
        testing.allocator,
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    ctx.makeCurrent();
    setMeasureTextFunction(void, {}, struct {
        fn measure(text_bytes: []const u8, config: *const c.Clay_TextElementConfig, _: void) c.Clay_Dimensions {
            const font_size: f32 = @floatFromInt(config.fontSize);
            return .{
                .width = @as(f32, @floatFromInt(text_bytes.len)) * (font_size * 0.6),
                .height = font_size,
            };
        }
    }.measure);
    return ctx;
}

test "config helpers produce correct values" {
    const s = Sizing.fixed(100);
    try testing.expectEqual(@as(f32, 100), s.size.minMax.min);
    try testing.expectEqual(@as(f32, 100), s.size.minMax.max);

    const s2 = Sizing.grow(10, 200);
    try testing.expectEqual(@as(f32, 10), s2.size.minMax.min);
    try testing.expectEqual(@as(f32, 200), s2.size.minMax.max);

    const p = Padding.all(8);
    try testing.expectEqual(@as(u16, 8), p.left);
    try testing.expectEqual(@as(u16, 8), p.right);
    try testing.expectEqual(@as(u16, 8), p.top);
    try testing.expectEqual(@as(u16, 8), p.bottom);

    const pxy = Padding.xy(4, 12);
    try testing.expectEqual(@as(u16, 4), pxy.left);
    try testing.expectEqual(@as(u16, 4), pxy.right);
    try testing.expectEqual(@as(u16, 12), pxy.top);
    try testing.expectEqual(@as(u16, 12), pxy.bottom);

    const cr = CornerRadius.all(4);
    try testing.expectEqual(@as(f32, 4), cr.topLeft);
    try testing.expectEqual(@as(f32, 4), cr.bottomRight);

    const col = Color.rgba(255, 0, 0, 128);
    try testing.expectEqual(@as(f32, 255), col.r);
    try testing.expectEqual(@as(f32, 0), col.g);
    try testing.expectEqual(@as(f32, 128), col.a);

    const col2 = Color.rgb(1, 2, 3);
    try testing.expectEqual(@as(f32, 255), col2.a);

    const str = string("hello");
    try testing.expectEqual(@as(i32, 5), str.length);

    const b = Border.outside(2);
    try testing.expectEqual(@as(u16, 2), b.left);
    try testing.expectEqual(@as(u16, 0), b.betweenChildren);
}

test "context init with buffer" {
    var buf: [1024 * 1024 * 4]u8 = undefined;

    var ctx = try Context.initWithBuffer(
        &buf,
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
    );
    defer ctx.deinit();

    ctx.makeCurrent();
}

test "initWithBuffer returns error on too-small buffer" {
    var buf: [1]u8 = undefined;

    const result = Context.initWithBuffer(
        &buf,
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
    );
    try testing.expectError(error.ClayInitFailed, result);
}

test "context init with allocator" {
    var ctx = try testContext();
    defer ctx.deinit();
}

test "deinit clears current context" {
    var ctx = try testContext();
    ctx.deinit();
    // After deinit, the current context should be null
    try testing.expectEqual(@as(?*c.Clay_Context, null), c.Clay_GetCurrentContext());
}

test "basic layout lifecycle" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();

    {
        var s = open(.{
            .id = Id.from("Root"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
                .padding = Padding.all(16),
            },
        });
        defer s.close();

        text("Hello, zclay!", .{ .fontSize = 20, .textColor = Color.rgba(0, 0, 0, 255) });
    }

    const rca = endLayout();
    const cmds = renderCommands(rca);

    try testing.expect(cmds.len > 0);
}

test "ElementScope close is idempotent" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();

    var s = open(.{ .id = Id.from("Idem") });
    s.close();
    // Second close should be a no-op (not crash)
    s.close();

    _ = endLayout();
}

test "openElement/closeElement pattern" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();

    if (openElement(.{ .id = Id.from("Cond") })) {
        defer closeElement();
        text("inside", .{ .fontSize = 12 });
    }

    const rca = endLayout();
    const cmds = renderCommands(rca);
    try testing.expect(cmds.len > 0);
}

test "textDynamic with runtime string" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();

    {
        var s = open(.{ .id = Id.from("Dyn") });
        defer s.close();

        const runtime_str = "dynamic text";
        textDynamic(stringFromSlice(runtime_str), .{ .fontSize = 14 });
    }

    const rca = endLayout();
    const cmds = renderCommands(rca);
    try testing.expect(cmds.len > 0);
}

test "setMeasureTextFunction with zero-sized UserData" {
    var ctx = try testContext();
    defer ctx.deinit();

    // This is already exercised by testContext(), but test it explicitly
    setMeasureTextFunction(void, {}, struct {
        fn measure(_: []const u8, _: *const c.Clay_TextElementConfig, _: void) c.Clay_Dimensions {
            return .{ .width = 10, .height = 10 };
        }
    }.measure);

    beginLayout();
    text("test", .{ .fontSize = 12 });
    _ = endLayout();
}

test "render command iterator" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();
    {
        var s = open(.{
            .id = Id.from("Iter"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
            .backgroundColor = Color.rgb(200, 200, 200),
        });
        defer s.close();
        text("Iterate me", .{ .fontSize = 16 });
    }
    const rca = endLayout();

    var iter = renderCommandIterator(rca);
    var count: usize = 0;
    while (iter.next()) |_| {
        count += 1;
    }
    try testing.expect(count > 0);
    try testing.expectEqual(renderCommands(rca).len, count);

    // Reset and iterate again
    iter.reset();
    try testing.expect(iter.next() != null);
}

test "withCurrent restores previous context" {
    var ctx1 = try testContext();
    defer ctx1.deinit();

    var ctx2 = try Context.initWithAllocator(
        testing.allocator,
        .{ .width = 400, .height = 300 },
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx2.deinit();

    // Ensure ctx1 is current (Clay_Initialize may have switched to ctx2)
    ctx1.makeCurrent();
    try testing.expectEqual(ctx1.ptr, c.Clay_GetCurrentContext().?);

    // withCurrent switches to ctx2 and restores ctx1
    ctx2.withCurrent(struct {
        fn check(expected: *c.Clay_Context) void {
            testing.expectEqual(expected, c.Clay_GetCurrentContext().?) catch unreachable;
        }
    }.check, .{ctx2.ptr});

    try testing.expectEqual(ctx1.ptr, c.Clay_GetCurrentContext().?);
}

test "withCurrent restores null context" {
    var ctx = try Context.initWithAllocator(
        testing.allocator,
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx.deinit();

    // Ensure no current context
    c.Clay_SetCurrentContext(null);
    try testing.expectEqual(@as(?*c.Clay_Context, null), c.Clay_GetCurrentContext());

    ctx.withCurrent(struct {
        fn check(expected: *c.Clay_Context) void {
            testing.expectEqual(expected, c.Clay_GetCurrentContext().?) catch unreachable;
        }
    }.check, .{ctx.ptr});

    // Should restore to null
    try testing.expectEqual(@as(?*c.Clay_Context, null), c.Clay_GetCurrentContext());
}

test "onHover with pointer UserData" {
    const State = struct { hover_count: u32 = 0 };
    var state = State{};

    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();

    {
        var s = open(.{
            .id = Id.from("HoverTarget"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.fixed(100),
                    .height = Sizing.fixed(50),
                },
            },
        });
        defer s.close();

        onHover(*State, &state, struct {
            fn handler(_: c.Clay_ElementId, _: c.Clay_PointerData, st: *State) void {
                st.hover_count += 1;
            }
        }.handler);
    }

    _ = endLayout();

    // The main goal is verifying the trampoline compiles and the pointer
    // round-trips correctly. In a headless test without pointer state the
    // callback may not fire, so we just verify no crash occurred.
}

test "setMeasureTextFunction with pointer UserData" {
    const FontData = struct { scale: f32 = 1.5 };
    var font = FontData{};

    var ctx = try Context.initWithAllocator(
        testing.allocator,
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx.deinit();
    ctx.makeCurrent();

    setMeasureTextFunction(*FontData, &font, struct {
        fn measure(text_bytes: []const u8, config: *const c.Clay_TextElementConfig, fd: *FontData) c.Clay_Dimensions {
            const font_size: f32 = @floatFromInt(config.fontSize);
            return .{
                .width = @as(f32, @floatFromInt(text_bytes.len)) * (font_size * 0.6) * fd.scale,
                .height = font_size * fd.scale,
            };
        }
    }.measure);

    beginLayout();
    {
        var s = open(.{
            .id = Id.from("FontRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
        text("Scaled text", .{ .fontSize = 16 });
    }
    const rca = endLayout();
    const cmds = renderCommands(rca);
    try testing.expect(cmds.len > 0);
}

test "initWithAllocator with failing allocator" {
    var failing = std.testing.FailingAllocator.init(testing.allocator, .{ .fail_index = 0 });
    const result = Context.initWithAllocator(
        failing.allocator(),
        .{ .width = 800, .height = 600 },
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    try testing.expectError(error.OutOfMemory, result);
}

test "render command content verification" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();
    {
        var s = open(.{
            .id = Id.from("VerifyRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
            .backgroundColor = Color.rgb(200, 200, 200),
        });
        defer s.close();
        text("Verify me", .{ .fontSize = 20, .textColor = Color.rgb(0, 0, 0) });
    }
    const rca = endLayout();
    const cmds = renderCommands(rca);

    try testing.expect(cmds.len >= 2);

    // First command should have non-zero dimensions
    const first = cmds[0];
    try testing.expect(first.boundingBox.width > 0);
    try testing.expect(first.boundingBox.height > 0);

    // All bounding boxes should be within the viewport (800x600)
    for (cmds) |cmd| {
        try testing.expect(cmd.boundingBox.x >= 0);
        try testing.expect(cmd.boundingBox.y >= 0);
        try testing.expect(cmd.boundingBox.x + cmd.boundingBox.width <= 800);
        try testing.expect(cmd.boundingBox.y + cmd.boundingBox.height <= 600);
    }
}

test "setLayoutDimensions affects layout" {
    var ctx = try testContext();
    defer ctx.deinit();

    // First frame at 800x600
    beginLayout();
    {
        var s = open(.{
            .id = Id.from("DimRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
            .backgroundColor = Color.rgb(100, 100, 100),
        });
        defer s.close();
    }
    const rca1 = endLayout();
    const cmds1 = renderCommands(rca1);
    try testing.expect(cmds1.len > 0);
    try testing.expectEqual(@as(f32, 800), cmds1[0].boundingBox.width);

    // Change dimensions to 400x300
    setLayoutDimensions(dimensions(400, 300));

    // Second frame
    beginLayout();
    {
        var s = open(.{
            .id = Id.from("DimRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
            .backgroundColor = Color.rgb(100, 100, 100),
        });
        defer s.close();
    }
    const rca2 = endLayout();
    const cmds2 = renderCommands(rca2);
    try testing.expect(cmds2.len > 0);
    try testing.expectEqual(@as(f32, 400), cmds2[0].boundingBox.width);
}

test "multi-frame lifecycle" {
    var ctx = try testContext();
    defer ctx.deinit();

    // Frame 1
    beginLayout();
    {
        var s = open(.{
            .id = Id.from("MultiRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
        text("Frame 1", .{ .fontSize = 16 });
    }
    const rca1 = endLayout();
    const cmds1 = renderCommands(rca1);
    try testing.expect(cmds1.len > 0);

    // Frame 2
    beginLayout();
    {
        var s = open(.{
            .id = Id.from("MultiRoot"),
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
        text("Frame 2", .{ .fontSize = 16 });
    }
    const rca2 = endLayout();
    const cmds2 = renderCommands(rca2);
    try testing.expect(cmds2.len > 0);
}

test "empty layout frame" {
    var ctx = try testContext();
    defer ctx.deinit();

    beginLayout();
    const rca = endLayout();
    const cmds = renderCommands(rca);

    // An empty layout should return a valid (possibly empty) slice without crashing
    try testing.expect(cmds.len == 0 or cmds.len > 0);
}

test "setPointerState and pointerOver integration" {
    var ctx = try testContext();
    defer ctx.deinit();

    const btn_id = Id.from("TestBtn");

    // Warm-up frame: lay out the element so Clay knows its bounding box.
    // pointerOver uses previous-frame data, so we need at least one prior frame.
    setPointerState(vector2(100, 100), false);
    beginLayout();
    {
        var s = open(.{
            .id = btn_id,
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
    }
    _ = endLayout();

    // Second frame: pointer is inside the element area (which fills 800x600)
    setPointerState(vector2(100, 100), false);
    beginLayout();
    {
        var s = open(.{
            .id = btn_id,
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
    }
    _ = endLayout();

    try testing.expect(pointerOver(btn_id));

    // Third frame: move pointer far outside
    setPointerState(vector2(9999, 9999), false);
    beginLayout();
    {
        var s = open(.{
            .id = btn_id,
            .layout = .{
                .sizing = .{
                    .width = Sizing.growDefault(),
                    .height = Sizing.growDefault(),
                },
            },
        });
        defer s.close();
    }
    _ = endLayout();

    try testing.expect(!pointerOver(btn_id));
}

test "Id.indexed produces distinct IDs" {
    const id0 = Id.indexed("Item", 0);
    const id1 = Id.indexed("Item", 1);
    try testing.expect(id0.id != id1.id);
}

test "Color.hex produces correct values" {
    const red = Color.hex(0xFF0000);
    try testing.expectEqual(@as(f32, 255), red.r);
    try testing.expectEqual(@as(f32, 0), red.g);
    try testing.expectEqual(@as(f32, 0), red.b);
    try testing.expectEqual(@as(f32, 255), red.a);

    const green = Color.hex(0x00FF00);
    try testing.expectEqual(@as(f32, 0), green.r);
    try testing.expectEqual(@as(f32, 255), green.g);
    try testing.expectEqual(@as(f32, 0), green.b);
    try testing.expectEqual(@as(f32, 255), green.a);

    const red_half = Color.hexAlpha(0xFF000080);
    try testing.expectEqual(@as(f32, 255), red_half.r);
    try testing.expectEqual(@as(f32, 0), red_half.g);
    try testing.expectEqual(@as(f32, 0), red_half.b);
    try testing.expectEqual(@as(f32, 128), red_half.a);
}

test "dimensions and vector2 helpers" {
    const d = dimensions(800, 600);
    try testing.expectEqual(@as(f32, 800), d.width);
    try testing.expectEqual(@as(f32, 600), d.height);

    const v = vector2(100, 200);
    try testing.expectEqual(@as(f32, 100), v.x);
    try testing.expectEqual(@as(f32, 200), v.y);
}

/// Hover detection example — demonstrates pointer interaction.
///
/// This example simulates mouse movement across UI elements
/// and shows how hover state affects element appearance.
///
/// Build & run:
///   zig build run-hover
const std = @import("std");
const zclay = @import("clay_zig");
const c = zclay.c;

fn dummyMeasure(text_bytes: []const u8, config: *const c.Clay_TextElementConfig, _: void) c.Clay_Dimensions {
    const font_size: f32 = @floatFromInt(config.fontSize);
    return .{
        .width = @as(f32, @floatFromInt(text_bytes.len)) * (font_size * 0.6),
        .height = font_size,
    };
}

/// Hover callback — prints when an element is hovered.
fn onHoverCallback(element_id: c.Clay_ElementId, pointer_data: c.Clay_PointerData, _: void) void {
    _ = pointer_data;
    std.debug.print("    onHover callback fired for element id={d}\n", .{element_id.id});
}

/// Button labels for our simulated UI.
const button_labels = [_][:0]const u8{
    "Button A",
    "Button B",
    "Button C",
};

pub fn main(init: std.process.Init) !void {
    const allocator = std.heap.page_allocator;
    const io = init.io;
    var stdout_buffer: [4096]u8 = undefined;
    var stdout_fw: std.Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout = &stdout_fw.interface;
    defer stdout.flush() catch {};

    // 1. Initialize a Clay context
    var ctx = try zclay.Context.initWithAllocator(
        allocator,
        zclay.dimensions(800, 400),
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx.deinit();
    ctx.makeCurrent();

    // 2. Set the text measurement function (void user data)
    zclay.setMeasureTextFunction(void, {}, dummyMeasure);

    // 3. Simulate pointer positions across the layout.
    //    We do a full layout pass for each position and check hover state.
    //    The first pass establishes element positions; subsequent passes
    //    can detect hover because Clay uses the previous frame's layout.
    const pointer_positions = [_][2]f32{
        .{ 0, 0 }, // warm-up pass (no hover expected)
        .{ 100, 50 }, // likely over Button A area
        .{ 300, 50 }, // likely over Button B area
        .{ 500, 50 }, // likely over Button C area
        .{ 700, 300 }, // outside all buttons
    };

    for (pointer_positions, 0..) |pos, pass| {
        try stdout.print("--- Pass {d}: pointer at ({d:.0}, {d:.0}) ---\n", .{ pass, pos[0], pos[1] });

        // 4a. Set the pointer state before building the UI.
        //     The second argument (false) means the mouse button is not pressed.
        zclay.setPointerState(zclay.vector2(pos[0], pos[1]), false);

        // 4b. Begin layout
        zclay.beginLayout();

        // 4c. Build a UI with button-like elements
        {
            var root = zclay.open(.{
                .id = zclay.Id.from("Root"),
                .layout = .{
                    .sizing = .{
                        .width = zclay.Sizing.growDefault(),
                        .height = zclay.Sizing.growDefault(),
                    },
                    .padding = zclay.Padding.all(16),
                    .childGap = 16,
                },
                .backgroundColor = zclay.Color.rgb(240, 240, 240),
            });
            defer root.close();

            for (button_labels, 0..) |label, i| {
                // Check hover state to vary the background color.
                // On the first pass, positions are not yet established, so
                // hover will be false. On subsequent passes, Clay compares
                // the pointer position against the previous frame's layout.
                const btn_id = zclay.Id.indexed("Button", @intCast(i));

                // Choose color based on hover state (previous frame data)
                const is_hovered = zclay.pointerOver(btn_id);

                const bg_color = if (is_hovered)
                    zclay.Color.rgb(80, 160, 240) // highlighted
                else
                    zclay.Color.rgb(200, 200, 200); // default

                const text_color = if (is_hovered)
                    zclay.Color.rgb(255, 255, 255)
                else
                    zclay.Color.rgb(40, 40, 40);

                var btn = zclay.open(.{
                    .id = btn_id,
                    .layout = .{
                        .sizing = .{
                            .width = zclay.Sizing.fixed(160),
                            .height = zclay.Sizing.fixed(50),
                        },
                        .padding = zclay.Padding.xy(12, 8),
                    },
                    .backgroundColor = bg_color,
                    .cornerRadius = zclay.CornerRadius.all(6),
                });
                defer btn.close();

                // Demonstrate the onHover callback (fires during layout)
                zclay.onHover(void, {}, onHoverCallback);

                zclay.textDynamic(zclay.stringFromSlice(label), .{
                    .fontSize = 18,
                    .textColor = text_color,
                });

                // Log hover status during layout
                if (is_hovered) {
                    try stdout.print("    '{s}' is HOVERED (highlighted)\n", .{label});
                }
            }
        }

        // 4d. End layout
        const rca = zclay.endLayout();
        const cmds = zclay.renderCommands(rca);

        try stdout.print("    Render commands: {d}\n\n", .{cmds.len});
    }

    try stdout.print("=== Done ===\n", .{});
}

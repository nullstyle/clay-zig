/// Render command dispatch example — demonstrates how to process
/// Clay render commands for a hypothetical renderer.
///
/// This example shows the complete pattern for handling each
/// render command type that Clay can produce.
///
/// Build & run:
///   zig build run-render-dispatch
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
        zclay.dimensions(800, 600),
        .{ .errorHandlerFunction = null, .userData = null },
        .{},
    );
    defer ctx.deinit();
    ctx.makeCurrent();

    // 2. Set a dummy text measurement function (void user data — no state needed)
    zclay.setMeasureTextFunction(void, {}, dummyMeasure);

    // 3. Begin layout
    zclay.beginLayout();

    // 4. Build a UI with rectangles, text, borders, and nested elements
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
                .childGap = 12,
            },
            .backgroundColor = zclay.Color.rgb(245, 245, 245),
        });
        defer root.close();

        // A header with a colored background
        {
            var header = zclay.open(.{
                .id = zclay.Id.from("Header"),
                .layout = .{
                    .sizing = .{
                        .width = zclay.Sizing.growDefault(),
                    },
                    .padding = zclay.Padding.xy(12, 8),
                },
                .backgroundColor = zclay.Color.rgb(60, 120, 200),
                .cornerRadius = zclay.CornerRadius.all(4),
            });
            defer header.close();

            zclay.text("Render Dispatch Example", .{
                .fontSize = 24,
                .textColor = zclay.Color.rgb(255, 255, 255),
            });
        }

        // A content area with a border
        {
            var content = zclay.open(.{
                .id = zclay.Id.from("Content"),
                .layout = .{
                    .sizing = .{
                        .width = zclay.Sizing.growDefault(),
                    },
                    .padding = zclay.Padding.all(10),
                    .layoutDirection = zclay.LayoutDirection.top_to_bottom,
                    .childGap = 6,
                },
                .backgroundColor = zclay.Color.rgb(255, 255, 255),
                .border = .{
                    .color = zclay.Color.rgb(180, 180, 180),
                    .width = zclay.Border.outside(2),
                },
            });
            defer content.close();

            zclay.text("This is a bordered content area.", .{
                .fontSize = 16,
                .textColor = zclay.Color.rgb(40, 40, 40),
            });

            // Nested items to generate multiple render commands
            for (0..3) |i| {
                var item = zclay.open(.{
                    .id = zclay.Id.indexed("Item", @intCast(i)),
                    .layout = .{
                        .padding = zclay.Padding.xy(8, 4),
                    },
                    .backgroundColor = zclay.Color.rgb(230, 240, 250),
                    .cornerRadius = zclay.CornerRadius.all(2),
                });
                defer item.close();

                zclay.text("List item", .{
                    .fontSize = 14,
                    .textColor = zclay.Color.rgb(60, 60, 60),
                });
            }
        }
    }

    // 5. End layout and get render commands
    const rca = zclay.endLayout();
    const cmds = zclay.renderCommands(rca);

    try stdout.print("=== Render Command Dispatch ===\n", .{});
    try stdout.print("Total commands: {d}\n\n", .{cmds.len});

    // 6. Dispatch each render command by type
    for (cmds, 0..) |cmd, i| {
        const bb = cmd.boundingBox;

        if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_RECTANGLE) {
            // Rectangle: draw a filled rectangle with optional rounded corners
            const rect = cmd.renderData.rectangle;
            try stdout.print("[{d}] Draw rectangle at ({d:.0},{d:.0}) size ({d:.0},{d:.0})" ++
                " color ({d:.0},{d:.0},{d:.0},{d:.0})" ++
                " cornerRadius=({d:.1},{d:.1},{d:.1},{d:.1})\n", .{
                i,
                bb.x,
                bb.y,
                bb.width,
                bb.height,
                rect.backgroundColor.r,
                rect.backgroundColor.g,
                rect.backgroundColor.b,
                rect.backgroundColor.a,
                rect.cornerRadius.topLeft,
                rect.cornerRadius.topRight,
                rect.cornerRadius.bottomLeft,
                rect.cornerRadius.bottomRight,
            });
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_TEXT) {
            // Text: render a string at a position with font settings
            const txt = cmd.renderData.text;
            const len: usize = if (txt.stringContents.length > 0) @intCast(txt.stringContents.length) else 0;
            const chars: []const u8 = if (txt.stringContents.chars) |p| p[0..len] else &.{};
            try stdout.print("[{d}] Draw text '{s}' at ({d:.0},{d:.0})" ++
                " fontSize={d} color=({d:.0},{d:.0},{d:.0},{d:.0})\n", .{
                i,
                chars,
                bb.x,
                bb.y,
                txt.fontSize,
                txt.textColor.r,
                txt.textColor.g,
                txt.textColor.b,
                txt.textColor.a,
            });
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_BORDER) {
            // Border: draw border edges around an element
            const brd = cmd.renderData.border;
            try stdout.print("[{d}] Draw border at ({d:.0},{d:.0}) size ({d:.0},{d:.0})" ++
                " color=({d:.0},{d:.0},{d:.0},{d:.0})" ++
                " widths=(L:{d},R:{d},T:{d},B:{d})\n", .{
                i,
                bb.x,
                bb.y,
                bb.width,
                bb.height,
                brd.color.r,
                brd.color.g,
                brd.color.b,
                brd.color.a,
                brd.width.left,
                brd.width.right,
                brd.width.top,
                brd.width.bottom,
            });
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_SCISSOR_START) {
            // Scissor start: begin a clip region
            try stdout.print("[{d}] Begin clip region at ({d:.0},{d:.0}) size ({d:.0},{d:.0})\n", .{
                i,
                bb.x,
                bb.y,
                bb.width,
                bb.height,
            });
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_SCISSOR_END) {
            // Scissor end: restore previous clip region
            try stdout.print("[{d}] End clip region\n", .{i});
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_IMAGE) {
            // Image: draw an image at the given bounding box
            try stdout.print("[{d}] Draw image at ({d:.0},{d:.0}) size ({d:.0},{d:.0})\n", .{
                i,
                bb.x,
                bb.y,
                bb.width,
                bb.height,
            });
        } else if (cmd.commandType == c.CLAY_RENDER_COMMAND_TYPE_CUSTOM) {
            // Custom: pass to a user-defined renderer
            try stdout.print("[{d}] Custom render at ({d:.0},{d:.0}) size ({d:.0},{d:.0})\n", .{
                i,
                bb.x,
                bb.y,
                bb.width,
                bb.height,
            });
        } else {
            try stdout.print("[{d}] Unknown command type={d}\n", .{ i, cmd.commandType });
        }
    }

    try stdout.print("\n=== Done ===\n", .{});
}

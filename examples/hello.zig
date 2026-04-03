/// Minimal zclay example — demonstrates the core lifecycle.
///
/// This example does not render to a window; it simply runs a single
/// layout pass and prints the resulting render commands to stdout.
///
/// Build & run:
///   zig build run-example
const std = @import("std");
const zclay = @import("clay_zig");

fn dummyMeasure(text_bytes: []const u8, config: *const zclay.c.Clay_TextElementConfig, _: void) zclay.c.Clay_Dimensions {
    // Approximate: 8px per character width, fontSize for height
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

    // 1. Create a context
    var ctx = try zclay.Context.init(allocator, 800, 600);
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

        zclay.text("Hello from zclay!", .{
            .fontSize = 24,
            .textColor = zclay.Color.rgb(0, 0, 0),
        });

        zclay.text("This is a minimal example.", .{
            .fontSize = 16,
            .textColor = zclay.Color.rgb(80, 80, 80),
        });
    }

    // 5. End layout and get render commands
    const rca = zclay.endLayout();
    const cmds = zclay.renderCommands(rca);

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

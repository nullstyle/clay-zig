/// Safe iteration helpers for Clay render commands.
///
/// Clay produces a `Clay_RenderCommandArray` from `Clay_EndLayout`.
/// This module wraps it with safe Zig slice access and an iterator.
const c = @import("clay_c");

/// Convert a `Clay_RenderCommandArray` to a Zig slice for safe iteration.
///
/// ```zig
/// const cmds = zclay.renderCommands(zclay.endLayout());
/// for (cmds) |cmd| {
///     switch (cmd.commandType) { ... }
/// }
/// ```
pub fn slice(rca: c.Clay_RenderCommandArray) []const c.Clay_RenderCommand {
    if (rca.length <= 0 or rca.internalArray == null) return &.{};
    const ptr: [*]const c.Clay_RenderCommand = @ptrCast(@alignCast(rca.internalArray));
    return ptr[0..@intCast(rca.length)];
}

/// An iterator over render commands, useful when you need the index.
pub const Iterator = struct {
    commands: []const c.Clay_RenderCommand,
    index: usize = 0,

    pub fn next(self: *Iterator) ?*const c.Clay_RenderCommand {
        if (self.index >= self.commands.len) return null;
        const cmd = &self.commands[self.index];
        self.index += 1;
        return cmd;
    }

    pub fn reset(self: *Iterator) void {
        self.index = 0;
    }
};

/// Create an iterator from a `Clay_RenderCommandArray`.
pub fn iterator(rca: c.Clay_RenderCommandArray) Iterator {
    return .{ .commands = slice(rca) };
}

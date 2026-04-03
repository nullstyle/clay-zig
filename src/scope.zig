/// Element scope guards and DSL front-ends.
///
/// Provides three ways to declare Clay UI hierarchies from Zig:
///
/// **A) Scope guard + defer (recommended)**:
/// ```zig
/// var s = zclay.open(.{ .id = zclay.Id.from("Outer"), .layout = .{ .padding = zclay.Padding.all(16) } });
/// defer s.close();
/// zclay.text("Hello", .{ .fontSize = 20 });
/// ```
///
/// **B) Open/close with bool return (conditional rendering)**:
/// ```zig
/// if (zclay.openElement(.{ ... })) {
///     defer zclay.closeElement();
///     // children
/// }
/// ```
const c = @import("clay_c");
const internal = @import("internal.zig");
const config_mod = @import("config.zig");

// ── Front-end A: Scope guard + defer ─────────────────────────────────

/// An RAII-style scope guard that ensures `Clay__CloseElement` is called.
pub const ElementScope = struct {
    active: bool = true,

    /// Close the element scope. Safe to call multiple times (idempotent).
    pub fn close(self: *ElementScope) void {
        if (self.active) {
            internal.closeElement();
            self.active = false;
        }
    }
};

/// Open a new Clay element and return a scope guard.
///
/// **Usage** (recommended pattern):
/// ```zig
/// var s = zclay.open(.{ .id = zclay.Id.from("Box"), .layout = .{ ... } });
/// defer s.close();
/// // declare children here
/// ```
pub fn open(decl: c.Clay_ElementDeclaration) ElementScope {
    internal.openElement();
    internal.configureOpenElement(decl);
    return .{};
}

// ── Front-end B: Open/close with bool return ─────────────────────────

/// Open a Clay element. Always returns `true` so it can be used in an
/// `if` expression for conditional subtree rendering.
///
/// **Usage**:
/// ```zig
/// if (zclay.openElement(.{ ... })) {
///     defer zclay.closeElement();
///     // children
/// }
/// ```
pub fn openElement(decl: c.Clay_ElementDeclaration) bool {
    internal.openElement();
    internal.configureOpenElement(decl);
    return true;
}

/// Close the most recently opened element.
pub fn closeElement() void {
    internal.closeElement();
}

// ── Text element ─────────────────────────────────────────────────────

/// Declare a text element (self-closing).
///
/// Equivalent to `CLAY_TEXT(text, config)`.
pub fn text(comptime s: [:0]const u8, config: c.Clay_TextElementConfig) void {
    internal.openTextElement(
        config_mod.string(s),
        internal.storeTextElementConfig(config),
    );
}

/// Declare a text element with a runtime `Clay_String`.
pub fn textDynamic(str: c.Clay_String, config: c.Clay_TextElementConfig) void {
    internal.openTextElement(str, internal.storeTextElementConfig(config));
}

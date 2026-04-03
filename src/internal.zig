/// Internal symbol isolation layer.
///
/// This is the **only** module that touches Clay's `Clay__...` internal
/// functions. All macro-emulation logic routes through here so that
/// breakage from upstream Clay updates becomes an immediate compile error.
const c = @import("clay_c");

// ---------------------------------------------------------------------------
// Compile-time guards: verify that the expected internal symbols exist.
// If Clay renames or removes any of these, the build will fail here with
// a clear message rather than producing mysterious linker errors.
// ---------------------------------------------------------------------------
comptime {
    if (!@hasDecl(c, "Clay__OpenElement"))
        @compileError("Clay internal API changed: missing Clay__OpenElement");
    if (!@hasDecl(c, "Clay__CloseElement"))
        @compileError("Clay internal API changed: missing Clay__CloseElement");
    if (!@hasDecl(c, "Clay__ConfigureOpenElement"))
        @compileError("Clay internal API changed: missing Clay__ConfigureOpenElement");
    if (!@hasDecl(c, "Clay__OpenTextElement"))
        @compileError("Clay internal API changed: missing Clay__OpenTextElement");
    if (!@hasDecl(c, "Clay__HashString"))
        @compileError("Clay internal API changed: missing Clay__HashString");
    if (!@hasDecl(c, "Clay__StoreTextElementConfig"))
        @compileError("Clay internal API changed: missing Clay__StoreTextElementConfig");
    if (!@hasDecl(c, "Clay__GetParentElementId"))
        @compileError("Clay internal API changed: missing Clay__GetParentElementId");
}

// ---------------------------------------------------------------------------
// Thin wrappers over internal functions.
// ---------------------------------------------------------------------------

/// Opens a new layout element. Must be paired with `closeElement`.
pub inline fn openElement() void {
    c.Clay__OpenElement();
}

/// Configures the currently open element with the given declaration.
pub inline fn configureOpenElement(decl: c.Clay_ElementDeclaration) void {
    c.Clay__ConfigureOpenElement(decl);
}

/// Closes the most recently opened layout element.
pub inline fn closeElement() void {
    c.Clay__CloseElement();
}

/// Opens a text element (self-closing; no matching close needed).
pub inline fn openTextElement(text: c.Clay_String, config: *c.Clay_TextElementConfig) void {
    c.Clay__OpenTextElement(text, config);
}

/// Stores a text element config in Clay's arena and returns a pointer
/// that is valid for the current frame.
///
/// Panics if the Clay arena is exhausted. Size the arena appropriately
/// via `InitOptions.max_element_count` to prevent this.
pub inline fn storeTextElementConfig(config: c.Clay_TextElementConfig) *c.Clay_TextElementConfig {
    return c.Clay__StoreTextElementConfig(config) orelse
        @panic("Clay arena exhausted: cannot store text config");
}

/// Hashes a string to produce a `Clay_ElementId`.
pub inline fn hashString(key: c.Clay_String, offset: u32, seed: u32) c.Clay_ElementId {
    return c.Clay__HashString(key, offset, seed);
}

/// Returns the element ID of the current parent (used for local IDs).
pub inline fn getParentElementId() u32 {
    return c.Clay__GetParentElementId();
}

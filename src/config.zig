/// Ergonomic configuration helpers.
///
/// Provides Zig-friendly constructors that replace Clay's C macros such as
/// `CLAY_SIZING_GROW`, `CLAY_SIZING_FIXED`, `CLAY_PADDING_ALL`, `CLAY_ID`,
/// `CLAY_IDI`, `CLAY_CORNER_RADIUS`, and `CLAY_TEXT_CONFIG`.
const c = @import("clay_c");
const internal = @import("internal.zig");

// ── Element IDs ──────────────────────────────────────────────────────────

pub const Id = struct {
    /// Create an element ID from a comptime string literal.
    /// Equivalent to `CLAY_ID("SideBar")`.
    pub fn from(comptime label: [:0]const u8) c.Clay_ElementId {
        return internal.hashString(string(label), 0, 0);
    }

    /// Create an indexed element ID from a comptime string literal.
    /// Equivalent to `CLAY_IDI("Item", index)`.
    pub fn indexed(comptime label: [:0]const u8, index: u32) c.Clay_ElementId {
        return internal.hashString(string(label), index, 0);
    }

    /// Create a runtime (non-literal) element ID from a `Clay_String`.
    pub fn fromString(label: c.Clay_String) c.Clay_ElementId {
        return internal.hashString(label, 0, 0);
    }

    /// Create a runtime indexed element ID from a `Clay_String`.
    pub fn fromStringIndexed(label: c.Clay_String, index: u32) c.Clay_ElementId {
        return internal.hashString(label, index, 0);
    }

    /// Create a local ID (scoped to the current parent element).
    /// Equivalent to `CLAY_ID_LOCAL("label")`.
    pub fn local(comptime label: [:0]const u8) c.Clay_ElementId {
        return internal.hashString(string(label), 0, internal.getParentElementId());
    }

    /// Create a local indexed ID (scoped to the current parent element).
    /// Equivalent to `CLAY_IDI_LOCAL("label", index)`.
    pub fn localIndexed(comptime label: [:0]const u8, index: u32) c.Clay_ElementId {
        return internal.hashString(string(label), index, internal.getParentElementId());
    }
};

// ── Sizing ───────────────────────────────────────────────────────────────

pub const Sizing = struct {
    /// Equivalent to `CLAY_SIZING_FIT(min, max)`.
    pub fn fit(min_val: f32, max_val: f32) c.Clay_SizingAxis {
        return .{
            .size = .{ .minMax = .{ .min = min_val, .max = max_val } },
            .type = c.CLAY__SIZING_TYPE_FIT,
        };
    }

    /// Equivalent to `CLAY_SIZING_FIT()` with defaults (0, max float).
    pub fn fitDefault() c.Clay_SizingAxis {
        return .{
            .size = .{ .minMax = .{ .min = 0, .max = 0 } },
            .type = c.CLAY__SIZING_TYPE_FIT,
        };
    }

    /// Equivalent to `CLAY_SIZING_GROW(min, max)`.
    pub fn grow(min_val: f32, max_val: f32) c.Clay_SizingAxis {
        return .{
            .size = .{ .minMax = .{ .min = min_val, .max = max_val } },
            .type = c.CLAY__SIZING_TYPE_GROW,
        };
    }

    /// Equivalent to `CLAY_SIZING_GROW()` with defaults.
    pub fn growDefault() c.Clay_SizingAxis {
        return .{
            .size = .{ .minMax = .{ .min = 0, .max = 0 } },
            .type = c.CLAY__SIZING_TYPE_GROW,
        };
    }

    /// Equivalent to `CLAY_SIZING_FIXED(pixels)`.
    pub fn fixed(pixels: f32) c.Clay_SizingAxis {
        return .{
            .size = .{ .minMax = .{ .min = pixels, .max = pixels } },
            .type = c.CLAY__SIZING_TYPE_FIXED,
        };
    }

    /// Equivalent to `CLAY_SIZING_PERCENT(fraction)`.
    /// `fraction` is between 0.0 and 1.0 (e.g. 0.5 = 50%).
    pub fn percent(fraction: f32) c.Clay_SizingAxis {
        return .{
            .size = .{ .percent = fraction },
            .type = c.CLAY__SIZING_TYPE_PERCENT,
        };
    }
};

// ── Padding ──────────────────────────────────────────────────────────────

pub const Padding = struct {
    /// All four sides set to the same value.
    /// Equivalent to `CLAY_PADDING_ALL(px)`.
    pub fn all(px: u16) c.Clay_Padding {
        return .{ .left = px, .right = px, .top = px, .bottom = px };
    }

    /// Horizontal and vertical padding.
    pub fn xy(x: u16, y: u16) c.Clay_Padding {
        return .{ .left = x, .right = x, .top = y, .bottom = y };
    }

    /// Explicit per-side padding.
    pub fn sides(left: u16, right: u16, top: u16, bottom: u16) c.Clay_Padding {
        return .{ .left = left, .right = right, .top = top, .bottom = bottom };
    }
};

// ── Corner Radius ────────────────────────────────────────────────────────

pub const CornerRadius = struct {
    /// All four corners set to the same radius.
    /// Equivalent to `CLAY_CORNER_RADIUS(r)`.
    pub fn all(r: f32) c.Clay_CornerRadius {
        return .{
            .topLeft = r,
            .topRight = r,
            .bottomLeft = r,
            .bottomRight = r,
        };
    }

    /// Explicit per-corner radius.
    pub fn corners(tl: f32, tr: f32, bl: f32, br: f32) c.Clay_CornerRadius {
        return .{
            .topLeft = tl,
            .topRight = tr,
            .bottomLeft = bl,
            .bottomRight = br,
        };
    }
};

// ── Color ────────────────────────────────────────────────────────────────

pub const Color = struct {
    /// Create a color from RGBA values (0-255 convention).
    pub fn rgba(r: f32, g: f32, b: f32, a: f32) c.Clay_Color {
        return .{ .r = r, .g = g, .b = b, .a = a };
    }

    /// Create a fully opaque color.
    pub fn rgb(r: f32, g: f32, b: f32) c.Clay_Color {
        return .{ .r = r, .g = g, .b = b, .a = 255 };
    }

    /// Create a color from a hex RGB value (e.g., `0xFF0000` for red).
    pub fn hex(comptime_rgb: u24) c.Clay_Color {
        return .{
            .r = @floatFromInt((comptime_rgb >> 16) & 0xFF),
            .g = @floatFromInt((comptime_rgb >> 8) & 0xFF),
            .b = @floatFromInt(comptime_rgb & 0xFF),
            .a = 255,
        };
    }

    /// Create a color from a hex RGBA value (e.g., `0xFF0000FF` for opaque red).
    pub fn hexAlpha(rgba_val: u32) c.Clay_Color {
        return .{
            .r = @floatFromInt((rgba_val >> 24) & 0xFF),
            .g = @floatFromInt((rgba_val >> 16) & 0xFF),
            .b = @floatFromInt((rgba_val >> 8) & 0xFF),
            .a = @floatFromInt(rgba_val & 0xFF),
        };
    }
};

// ── String helpers ───────────────────────────────────────────────────────

/// Create a `Clay_String` from a comptime string literal.
/// Equivalent to `CLAY_STRING("text")`.
pub fn string(comptime s: [:0]const u8) c.Clay_String {
    return .{
        .isStaticallyAllocated = true,
        .length = @intCast(s.len),
        .chars = s.ptr,
    };
}

/// Create a `Clay_String` from a runtime Zig slice.
///
/// The length is truncated to `i32` range; UI text strings are
/// assumed to be well under 2 GiB.
pub fn stringFromSlice(s: []const u8) c.Clay_String {
    return .{
        .isStaticallyAllocated = false,
        .length = @intCast(s.len),
        .chars = s.ptr,
    };
}

// ── Geometry helpers ────────────────────────────────────────────────────

/// Create a `Clay_Dimensions` value.
pub fn dimensions(width: f32, height: f32) c.Clay_Dimensions {
    return .{ .width = width, .height = height };
}

/// Create a `Clay_Vector2` value.
pub fn vector2(x: f32, y: f32) c.Clay_Vector2 {
    return .{ .x = x, .y = y };
}

// ── Border helpers ───────────────────────────────────────────────────────

pub const Border = struct {
    /// All outside edges with the same width.
    pub fn outside(width: u16) c.Clay_BorderWidth {
        return .{
            .left = width,
            .right = width,
            .top = width,
            .bottom = width,
            .betweenChildren = 0,
        };
    }

    /// All edges including between children.
    pub fn allEdges(width: u16) c.Clay_BorderWidth {
        return .{
            .left = width,
            .right = width,
            .top = width,
            .bottom = width,
            .betweenChildren = width,
        };
    }
};

// ── Zig-friendly constant namespaces ────────────────────────────────────

/// Layout direction constants (replaces `c.CLAY_LEFT_TO_RIGHT`, etc.)
pub const LayoutDirection = struct {
    pub const left_to_right = c.CLAY_LEFT_TO_RIGHT;
    pub const top_to_bottom = c.CLAY_TOP_TO_BOTTOM;
};

/// Horizontal alignment constants (replaces `c.CLAY_ALIGN_X_LEFT`, etc.)
pub const AlignX = struct {
    pub const left = c.CLAY_ALIGN_X_LEFT;
    pub const right = c.CLAY_ALIGN_X_RIGHT;
    pub const center = c.CLAY_ALIGN_X_CENTER;
};

/// Vertical alignment constants (replaces `c.CLAY_ALIGN_Y_TOP`, etc.)
pub const AlignY = struct {
    pub const top = c.CLAY_ALIGN_Y_TOP;
    pub const bottom = c.CLAY_ALIGN_Y_BOTTOM;
    pub const center = c.CLAY_ALIGN_Y_CENTER;
};

/// Text wrapping mode constants (replaces `c.CLAY_TEXT_WRAP_WORDS`, etc.)
pub const TextWrap = struct {
    pub const words = c.CLAY_TEXT_WRAP_WORDS;
    pub const newlines = c.CLAY_TEXT_WRAP_NEWLINES;
    pub const none = c.CLAY_TEXT_WRAP_NONE;
};

/// Floating element attach point constants (replaces `c.CLAY_ATTACH_POINT_LEFT_TOP`, etc.)
pub const AttachPoint = struct {
    pub const left_top = c.CLAY_ATTACH_POINT_LEFT_TOP;
    pub const left_center = c.CLAY_ATTACH_POINT_LEFT_CENTER;
    pub const left_bottom = c.CLAY_ATTACH_POINT_LEFT_BOTTOM;
    pub const center_top = c.CLAY_ATTACH_POINT_CENTER_TOP;
    pub const center_center = c.CLAY_ATTACH_POINT_CENTER_CENTER;
    pub const center_bottom = c.CLAY_ATTACH_POINT_CENTER_BOTTOM;
    pub const right_top = c.CLAY_ATTACH_POINT_RIGHT_TOP;
    pub const right_center = c.CLAY_ATTACH_POINT_RIGHT_CENTER;
    pub const right_bottom = c.CLAY_ATTACH_POINT_RIGHT_BOTTOM;
};

/// Floating element attach-to target constants (replaces `c.CLAY_ATTACH_TO_NONE`, etc.)
pub const AttachTo = struct {
    pub const none = c.CLAY_ATTACH_TO_NONE;
    pub const parent = c.CLAY_ATTACH_TO_PARENT;
    pub const element_with_id = c.CLAY_ATTACH_TO_ELEMENT_WITH_ID;
    pub const root = c.CLAY_ATTACH_TO_ROOT;
};

/// Pointer capture mode constants (replaces `c.CLAY_POINTER_CAPTURE_MODE_CAPTURE`, etc.)
pub const PointerCaptureMode = struct {
    pub const capture = c.CLAY_POINTER_CAPTURE_MODE_CAPTURE;
    pub const passthrough = c.CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH;
};

/// Pointer data state constants (replaces `c.CLAY_POINTER_DATA_PRESSED_THIS_FRAME`, etc.)
pub const PointerData = struct {
    pub const pressed_this_frame = c.CLAY_POINTER_DATA_PRESSED_THIS_FRAME;
    pub const pressed = c.CLAY_POINTER_DATA_PRESSED;
    pub const released_this_frame = c.CLAY_POINTER_DATA_RELEASED_THIS_FRAME;
    pub const released = c.CLAY_POINTER_DATA_RELEASED;
};

/// Render command type constants (replaces `c.CLAY_RENDER_COMMAND_TYPE_NONE`, etc.)
pub const RenderCommandType = struct {
    pub const none = c.CLAY_RENDER_COMMAND_TYPE_NONE;
    pub const rectangle = c.CLAY_RENDER_COMMAND_TYPE_RECTANGLE;
    pub const border = c.CLAY_RENDER_COMMAND_TYPE_BORDER;
    pub const text = c.CLAY_RENDER_COMMAND_TYPE_TEXT;
    pub const image = c.CLAY_RENDER_COMMAND_TYPE_IMAGE;
    pub const scissor_start = c.CLAY_RENDER_COMMAND_TYPE_SCISSOR_START;
    pub const scissor_end = c.CLAY_RENDER_COMMAND_TYPE_SCISSOR_END;
    pub const custom = c.CLAY_RENDER_COMMAND_TYPE_CUSTOM;
};

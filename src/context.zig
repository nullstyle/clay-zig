/// Context management and initialization.
///
/// Wraps Clay's arena-based initialization and multi-instance context
/// switching in a safe Zig API.
///
/// **Thread safety**: Clay is not safe for simultaneous multi-threaded
/// rendering across contexts. You may use separate contexts on separate
/// threads only if you ensure no two threads call Clay functions at the
/// same time.
const std = @import("std");
const c = @import("clay_c");

/// Options that affect memory requirements. Set these before calling
/// `initWithAllocator` to customise Clay's internal capacity.
pub const InitOptions = struct {
    max_element_count: ?i32 = null,
    max_measure_cache_words: ?i32 = null,
};

pub const Context = struct {
    ptr: *c.Clay_Context,
    backing_mem: []u8,
    allocator: ?std.mem.Allocator = null,

    // ── Constructors ─────────────────────────────────────────────────

    /// Convenience initializer with default error handler and options.
    pub fn init(alloc: std.mem.Allocator, width: f32, height: f32) error{ ClayInitFailed, OutOfMemory }!Context {
        return initWithAllocator(
            alloc,
            .{ .width = width, .height = height },
            .{ .errorHandlerFunction = null, .userData = null },
            .{},
        );
    }

    /// Initialize Clay using a caller-provided buffer.
    ///
    /// The buffer must be at least `Clay_MinMemorySize()` bytes.
    /// Ownership of the buffer remains with the caller.
    ///
    /// Note: `buf.len` is passed to Clay as a `usize`. On platforms where
    /// `usize` matches the C `size_t` this is always safe. If you ever
    /// cross-compile to a target with a smaller `usize`, ensure the buffer
    /// length fits in the target's `usize`.
    pub fn initWithBuffer(
        buf: []u8,
        dims: c.Clay_Dimensions,
        err_handler: c.Clay_ErrorHandler,
    ) error{ClayInitFailed}!Context {
        const arena = c.Clay_CreateArenaWithCapacityAndMemory(
            @intCast(buf.len),
            buf.ptr,
        );
        const ctx = c.Clay_Initialize(arena, dims, err_handler) orelse
            return error.ClayInitFailed;
        return .{
            .ptr = ctx,
            .backing_mem = buf,
            .allocator = null,
        };
    }

    /// Initialize Clay using a Zig allocator.
    ///
    /// The wrapper will:
    ///   1. Apply max settings (if any) via `Clay_SetMaxElementCount` etc.
    ///   2. Call `Clay_MinMemorySize()` to compute the required size.
    ///   3. Allocate the buffer.
    ///   4. Build the arena and initialize.
    ///
    /// Call `deinit` to free the backing memory.
    pub fn initWithAllocator(
        alloc: std.mem.Allocator,
        dims: c.Clay_Dimensions,
        err_handler: c.Clay_ErrorHandler,
        opts: InitOptions,
    ) error{ ClayInitFailed, OutOfMemory }!Context {
        // SetMaxElementCount / SetMaxMeasureTextCacheWordCount work
        // even without a current context — they set the global defaults.
        if (opts.max_element_count) |count| {
            c.Clay_SetMaxElementCount(count);
        }
        if (opts.max_measure_cache_words) |count| {
            c.Clay_SetMaxMeasureTextCacheWordCount(count);
        }

        const min_size = c.Clay_MinMemorySize();
        const size: usize = @intCast(min_size);
        const buf = try alloc.alloc(u8, size);
        errdefer alloc.free(buf);

        const arena = c.Clay_CreateArenaWithCapacityAndMemory(
            @intCast(buf.len),
            buf.ptr,
        );
        const ctx = c.Clay_Initialize(arena, dims, err_handler) orelse
            return error.ClayInitFailed;

        return .{
            .ptr = ctx,
            .backing_mem = buf,
            .allocator = alloc,
        };
    }

    // ── Destructor ───────────────────────────────────────────────────

    /// Free the backing memory if it was allocated by `initWithAllocator`.
    /// Also clears the current context if it points to this instance.
    ///
    /// Safe to call twice: after the first call, `allocator` is `null`
    /// so the second call will not attempt to free again.
    pub fn deinit(self: *Context) void {
        // Clear the global context pointer if it points to us,
        // preventing a dangling pointer in Clay__currentContext.
        if (c.Clay_GetCurrentContext() == self.ptr) {
            c.Clay_SetCurrentContext(null);
        }
        if (self.allocator) |alloc| {
            alloc.free(self.backing_mem);
        }
        self.allocator = null;
        self.ptr = undefined;
        self.backing_mem = undefined;
    }

    // ── Current-context management ───────────────────────────────────

    /// Make this context the active Clay context.
    pub fn makeCurrent(self: *Context) void {
        c.Clay_SetCurrentContext(self.ptr);
    }

    /// Temporarily switch to this context, run `func`, then restore the
    /// previous context (including null). Useful for multi-instance rendering.
    pub fn withCurrent(self: *Context, comptime func: anytype, args: anytype) @TypeOf(@call(.auto, func, args)) {
        const prev = c.Clay_GetCurrentContext();
        c.Clay_SetCurrentContext(self.ptr);
        defer c.Clay_SetCurrentContext(prev);
        return @call(.auto, func, args);
    }
};

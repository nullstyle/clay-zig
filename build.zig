const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Upstream Clay source
    const clay_upstream = b.dependency("clay", .{});

    // Build options for Clay preprocessor directives
    const clay_wasm = b.option(bool, "clay_wasm", "Define CLAY_WASM") orelse false;
    const clay_disable_culling = b.option(bool, "clay_disable_culling", "Define CLAY_DISABLE_CULLING") orelse false;
    const clay_disable_simd = b.option(bool, "clay_disable_simd", "Define CLAY_DISABLE_SIMD") orelse false;

    // Auto-detect WASM and SIMD from the resolved target
    const resolved = target.result;
    const is_wasm = resolved.cpu.arch == .wasm32 or resolved.cpu.arch == .wasm64;
    const is_x86 = resolved.cpu.arch == .x86 or resolved.cpu.arch == .x86_64;
    const has_sse2 = is_x86 and std.Target.x86.featureSetHas(resolved.cpu.features, .sse2);

    const effective_wasm = clay_wasm or is_wasm;
    const effective_disable_simd = clay_disable_simd or !has_sse2;

    // Collect C flags (max 4 flags)
    var c_flags_buf: [4][]const u8 = undefined;
    var c_flags_len: usize = 0;
    c_flags_buf[c_flags_len] = "-std=c99";
    c_flags_len += 1;
    if (effective_wasm) {
        c_flags_buf[c_flags_len] = "-DCLAY_WASM";
        c_flags_len += 1;
    }
    if (clay_disable_culling) {
        c_flags_buf[c_flags_len] = "-DCLAY_DISABLE_CULLING";
        c_flags_len += 1;
    }
    if (effective_disable_simd) {
        c_flags_buf[c_flags_len] = "-DCLAY_DISABLE_SIMD";
        c_flags_len += 1;
    }
    const c_flags = c_flags_buf[0..c_flags_len];

    // 1) Root module for the C static library
    //    Only link libc when SIMD is enabled, since libc is only needed for
    //    SIMD headers (emmintrin.h pulls in mm_malloc.h which needs stdlib.h).
    const clay_root_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = !effective_disable_simd,
    });
    clay_root_mod.addIncludePath(clay_upstream.path("."));
    clay_root_mod.addCSourceFiles(.{
        .files = &.{"c/clay_impl.c"},
        .flags = c_flags,
    });

    const clay_lib = b.addLibrary(.{
        .name = "clay",
        .root_module = clay_root_mod,
    });

    b.installArtifact(clay_lib);

    // 2) Translate-C step to produce raw bindings module
    //    Sync the same preprocessor defines used for the C compilation.
    const translate_c = b.addTranslateC(.{
        .root_source_file = clay_upstream.path("clay.h"),
        .target = target,
        .optimize = optimize,
        .link_libc = !effective_disable_simd,
    });
    translate_c.addIncludePath(clay_upstream.path("."));

    if (effective_wasm) {
        translate_c.defineCMacro("CLAY_WASM", "1");
    }
    if (clay_disable_culling) {
        translate_c.defineCMacro("CLAY_DISABLE_CULLING", "1");
    }
    if (effective_disable_simd) {
        translate_c.defineCMacro("CLAY_DISABLE_SIMD", "1");
    }

    const clay_c_mod = translate_c.createModule();

    // 3) Zig wrapper module (public, exposed to dependents)
    const zclay_mod = b.addModule("clay_zig", .{
        .root_source_file = b.path("src/zclay.zig"),
        .target = target,
        .optimize = optimize,
    });
    zclay_mod.addImport("clay_c", clay_c_mod);

    // Auto-link clay_lib so downstream consumers don't need a separate linkLibrary call
    zclay_mod.linkLibrary(clay_lib);

    // 4) Example executable (guarded: examples/ may not exist when consumed as a dependency)
    const examples_exist: bool = blk: {
        b.build_root.handle.access("examples/hello.zig", .{}) catch break :blk false;
        break :blk true;
    };
    if (examples_exist) {
        const example_mod = b.createModule(.{
            .root_source_file = b.path("examples/hello.zig"),
            .target = target,
            .optimize = optimize,
        });
        example_mod.addImport("clay_zig", zclay_mod);
        example_mod.linkLibrary(clay_lib);

        const example_exe = b.addExecutable(.{
            .name = "hello",
            .root_module = example_mod,
        });

        b.installArtifact(example_exe);

        const run_example = b.addRunArtifact(example_exe);
        const example_step = b.step("run-example", "Run the hello example");
        example_step.dependOn(&run_example.step);

        // Render dispatch example
        const render_dispatch_mod = b.createModule(.{
            .root_source_file = b.path("examples/render_dispatch.zig"),
            .target = target,
            .optimize = optimize,
        });
        render_dispatch_mod.addImport("clay_zig", zclay_mod);
        render_dispatch_mod.linkLibrary(clay_lib);

        const render_dispatch_exe = b.addExecutable(.{
            .name = "render_dispatch",
            .root_module = render_dispatch_mod,
        });

        b.installArtifact(render_dispatch_exe);

        const run_render_dispatch = b.addRunArtifact(render_dispatch_exe);
        const render_dispatch_step = b.step("run-render-dispatch", "Run the render dispatch example");
        render_dispatch_step.dependOn(&run_render_dispatch.step);

        // Hover example
        const hover_mod = b.createModule(.{
            .root_source_file = b.path("examples/hover.zig"),
            .target = target,
            .optimize = optimize,
        });
        hover_mod.addImport("clay_zig", zclay_mod);
        hover_mod.linkLibrary(clay_lib);

        const hover_exe = b.addExecutable(.{
            .name = "hover",
            .root_module = hover_mod,
        });

        b.installArtifact(hover_exe);

        const run_hover = b.addRunArtifact(hover_exe);
        const hover_step = b.step("run-hover", "Run the hover example");
        hover_step.dependOn(&run_hover.step);
    }

    // 5) Tests
    const test_mod = b.createModule(.{
        .root_source_file = b.path("src/zclay.zig"),
        .target = target,
        .optimize = optimize,
    });
    test_mod.addImport("clay_c", clay_c_mod);
    test_mod.linkLibrary(clay_lib);

    const tests = b.addTest(.{
        .root_module = test_mod,
    });

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run clay_zig unit tests");
    test_step.dependOn(&run_tests.step);
}

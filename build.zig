const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addModule("gnuplot_zig", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
    });

    const example = b.addExecutable(.{
        .name = "example1",
        .root_module = b.createModule(.{
            .root_source_file = b.path("examples/example1.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "gnuplot_zig", .module = mod },
            },
        }),
    });

    const install = b.addInstallArtifact(example, .{});
    const example_step = b.step("example1", "Build Example: examples/example1.zig");
    example_step.dependOn(&install.step);

    const run_cmd = b.addRunArtifact(example);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();

    const run_step = b.step("run", "Run example");
    run_step.dependOn(&run_cmd.step);

    const mod_tests = b.addTest(.{
        .root_module = mod,
    });
    const run_mod_tests = b.addRunArtifact(mod_tests);
    run_mod_tests.addPassthruArgs();
    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
}

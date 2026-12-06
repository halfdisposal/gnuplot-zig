const std = @import("std");
const builtin = @import("builtin");

fn exampleExists(b: *std.Build, path: []const u8) bool {
    std.Io.Dir.cwd().access(b.graph.io, path, .{}) catch return false;
    return true;
}


pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addModule("gnuplot_zig", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
    });

    const example_src = b.option([]const u8, "example", "Build Example") orelse "none";

    if (!std.mem.eql(u8, example_src, "none")) {
        const example_path = b.fmt("examples/{s}.zig", .{example_src});
        if (!exampleExists(b, example_path)) {
            std.log.err("Missing Example: {s}", .{example_path});
            std.process.exit(1);
        }

        const example = b.addExecutable(.{
            .name = example_src,
            .root_module = b.createModule(.{
                .root_source_file = b.path(example_path),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{ .name = "gnuplot_zig", .module = mod },
                },
            }),
        });

        const install = b.addInstallArtifact(example, .{});
        const example_step = b.step("example", "Build Example");
        example_step.dependOn(&install.step);

        const run_cmd = b.addRunArtifact(example);
        run_cmd.step.dependOn(b.getInstallStep());
        run_cmd.addPassthruArgs();

        const run_step = b.step("run", "Run example");
        run_step.dependOn(&run_cmd.step);

    }

    const mod_tests = b.addTest(.{
        .root_module = mod,
    });
    const run_mod_tests = b.addRunArtifact(mod_tests);
    run_mod_tests.addPassthruArgs();
    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
}

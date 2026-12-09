//! By convention, root.zig is the root source file when making a package.
const std = @import("std");
const Io = std.Io;
pub const Figure = @import("figure.zig");
pub const Subplot = @import("subplots.zig");
// pub const Figure3D = @import("figure3d.zig");
pub const Utils = @import("utils.zig");

pub const linspace = Utils.linspace;
pub const vspace = Utils.vspace;

test "tests" {
    _ = @import("test.zig");
}

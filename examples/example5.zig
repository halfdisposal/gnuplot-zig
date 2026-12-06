const std = @import("std");
const Io = std.Io;


const gnuplot = @import("gnuplot_zig");
const Figure3D = gnuplot.Figure3D;
const Utils = gnuplot.Utils;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure3D.init(io, gpa, .{});
    defer fig.deinit();


    const x = try Utils.vspace(0.0, 2 * std.math.pi, 100);
    const s = @sin(x);
    const c = @cos(x);

    fig.grid();
    fig.zlim(-1.0, 1.0);

    try fig.plot(x, s, c, .{});
    try fig.show();
    
}



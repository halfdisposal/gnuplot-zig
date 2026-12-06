const std = @import("std");
const Io = std.Io;


const gnuplot = @import("gnuplot_zig");
const Subplot = gnuplot.Subplot;
const Utils = gnuplot.Utils;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var sp = Subplot.init(io, gpa, 1, 2, .{});
    defer sp.deinit();

    const f1 = try sp.subplot(0, 0);
    const f2 = try sp.subplot(0, 1);

    const x = try Utils.vspace(0.0, 2 * std.math.pi, 100);
    const xc = try Utils.vspace(0.0, std.math.pi, 10);
    const s = @sin(x);
    const c = @cos(xc);

    try f1.grid();
    try f1.xlim(0.0, 6.0);
    try f1.ylim(-1.1, 1.1);
    try f1.xlabel("{/Symbol q}", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});
    try f1.ylabel("sin({/Symbol q})", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});

    try f2.grid();
    try f2.xlim(0.0, 3.5);
    try f2.ylim(-1.1, 1.1);
    try f2.xlabel("{/Symbol q}", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});
    try f2.ylabel("cos({/Symbol q})", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});

    // try sp.title("sin({/Symbol q}) cos({/Symbol q})");

    try f1.plot(x, s, .{.label = "Sin"});
    try f2.plot(xc, c, .{.label = "Cos", .linewidth = 2.0});

    // try fig.dump("examples/example5.gp");
    try sp.show();
}



const std = @import("std");
const Io = std.Io;


const gnuplot = @import("gnuplot_zig");
const Figure = gnuplot.Figure;
const Utils = gnuplot.Utils;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure.init(io, gpa, .{});
    defer fig.deinit();

    const x = try Utils.vspace(0.0, 2 * std.math.pi, 100);
    const xc = try Utils.vspace(0.0, std.math.pi, 10);
    const s = @sin(x);
    const c = @cos(xc);

    try fig.grid();
    try fig.xlim(0.0, 6.0);
    try fig.ylim(-1.1, 1.1);
    try fig.xlabel("{/Symbol q}", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});
    try fig.ylabel("y", .{.font = "FiraCode Nerd Font Mono", .color = "#191621", .fontsize = 12});
    try fig.title("sin({/Symbol q}) cos({/Symbol q})");

    try fig.plot(x, s, .{.label = "Sin"});
    try fig.plot(xc, c, .{.label = "Cos", .linewidth = 2.0});

    try fig.dump("examples/example4.gp");
    try fig.show();
}


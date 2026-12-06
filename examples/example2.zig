const std = @import("std");
const Io = std.Io;


const gnuplot = @import("gnuplot_zig");
const Figure = gnuplot.Figure;
const Utils = gnuplot.Utils;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure.init(io, gpa, .{.term = "windows", .width = 1024, .height = 750, .font = "FiraCode Nerd Font,12"});
    defer fig.deinit();

    try fig.plotFile("test.csv", 1, 2, true, ",", .{});
    try fig.show();
}

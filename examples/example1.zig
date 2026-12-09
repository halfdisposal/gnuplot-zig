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

    const x = Utils.linspace(1.0, 6.0, 5);
    const y1 = [_]f32{2.0, 3.0, 7.0, 5.0, 4.0};
    const y2 = [_]f32{4.0, 7.0, 3.0, 2.0, 8.0};

    fig.grid();
    fig.xlim(0.0, 6.0);
    fig.ylim(1.0, 9.0);

    fig.xlabel("x labeling with font", .{.font = "FiraCode Nerd Font Mono", .color = "#0000ff"});
    fig.ylabel("y", .{.fontsize = 12, .offset_x = 1, .offset_y = 1});

    try fig.plot(&x, &y1, .{ 
        .color = "#4000ff", 
        .label = "Line Plot", 
        .linetype = 3, 
        .linewidth = 3
    });
    try fig.plot(&x, &y2, .{
        .color = "#ff0040", 
        .label = "Line Plot", 
        .linetype = 2, 
        .linewidth = 3, 
        .points = true, 
        .pointsize = 1, 
        .pointstyle = 7, 
        .pointinterval = 1,
    });
    try fig.bar(&y2, .{});
    try fig.dump("examples/example1.gp");
    try fig.show();

}


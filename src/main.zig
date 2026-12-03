const std = @import("std");
const Io = std.Io;

const g = @import("root.zig");
const Figure = @import("figure.zig").Figure;
const Figure3D = @import("figure3d.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure.init(io, gpa, .{.term = "windows", .width = 1024, .height = 750, .font = "FiraCode Nerd Font,12"});
    defer fig.deinit();

    var fig3d = Figure3D.init(io, gpa, .{.term = "windows", .width = 1024, .height = 750, .pm3d = .{.at = .s}});
    defer fig3d.deinit();

    // const x = [_]i32{1, 2, 3, 4, 5};
    // const y = [_]i32{1, 2, 3, 4, 5};
    // const y2 = [_]i32{-1, -2, -3, -4, -5};
    // try fig.xlabel("x", .{});
    // try fig.ylabel("y", .{});
    // try fig.grid();
    // try fig.plot(&x, &y, .{.label = "line 1", .points = true});
    // try fig.scatter(&x, &y, .{.label = "points 1", .color = "red"});
    // try fig.plot(&x, &y2, .{.label = "line2"});
    // try fig.show();
    //
    // const image = [_]i32{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11};
    // try fig.imshow(&image, 4, 3, .{.cblabel = "label"});
    // try fig.axis("off");
    // try fig.show();
    //
    // try fig.imshow("fig.png", 4, 3, .{.cblabel = "label"});
    // try fig.axis("off");
    // try fig.show();
    //
    // const x2 = try g.linspace(0.0, 10.0, 10);
    // try fig.bar(&x2, .{.ticks = &.{"A", "B", "C"}, .color = "#ff00ef"});
    // try fig.ylim(0.0, 11.0);
    // try fig.xreverse();
    // try fig.show();
    //
    const x: @Vector(10, f32) = .{1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0};
    try fig.title("Bars");
    try fig.bar(x, .{.ticks = &.{"A", "B", "C"}, .color = "#ff00ef", .label = "Bars"});
    try fig.ylim(0.0, 11.0);
    try fig.xreverse();
    try fig.show();
    

    const x3: @Vector(100, f64) = try g.Utils.vspace(0.0, 6.28, 100);
    const y3: @Vector(100, f64) = @sin(x3);
    try fig3d.plot(x3, y3, @cos(y3), .{});
    try fig3d.grid();
    try fig3d.show();

    try fig.plotFile("test.csv", 1, 2, true, ",", .{});
    try fig.show();
}


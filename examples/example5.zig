const std = @import("std");
const Io = std.Io;


const gnuplot = @import("gnuplot_zig");
const Figure = gnuplot.Figure;
const Utils = gnuplot.Utils;


const print = std.debug.print;
fn check_type(x: anytype) void {
    const type_x = @TypeOf(x);
    const type_info = @typeInfo(type_x);
    print("Value: {any}\n", .{x});
    print("Type: {}\n", .{type_x});
    print("Type Info: {}\n", .{type_info});

    switch (type_info) {
        .vector => |v| {
            print("Vector\n", .{});
            print("Vector Child: {}\n", .{@typeInfo(v.child)});
        },
        .pointer => |p| {
            print("Pointer\n", .{});
            print("Pointer Child: {}\n", .{@typeInfo(p.child)});
        },
        else => {},
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure.init(io, gpa, .{});
    defer fig.deinit();


    const img: @Vector(12, f64) = Utils.vspace(0.0, 12.0, 12);

    fig.axis("off");

    fig.xlabel("x", .{});

    try fig.imshow(&img, 3, 4, .{.cbrangex = -1.0, .cbrangey = 5.5});
    try fig.dump("examples/example5.gp");
    try fig.show();
    
}




const std = @import("std");
const Io = std.Io;
const Utils = @import("utils.zig");

const FileTerm = @import("files.zig").FileTerm;
const file_terms = @import("files.zig").file_terms;
const fileTerm = @import("files.zig").fileTerm;

pub const Figure3D = @This();

width: u32,
height: u32,
term: []const u8,
gnuplot: []const u8,

pm3d: Pm3D,

data: std.ArrayList(u8) = .empty,
options: std.ArrayList(u8) = .empty,
clauses: std.ArrayList(u8) = .empty,
series_count: usize = 0,

io: Io,
allocator: std.mem.Allocator,

pub const Pm3DAt = enum {
    s,
    b,
    t,
};
pub const Pm3DDepth = enum {
    depthorder,
    scanautomatic,
    scanforward,
    scanbackward,
};
pub const Pm3DFlush = enum {
    center,
    begin,
    end,
};

pub const Pm3DInterpolate = struct { x: u32, y: u32 };

pub const Pm3D = struct {
    hidden3d: bool = true,
    at: Pm3DAt = .s,
    depth: Pm3DDepth = .scanautomatic,
    flush: Pm3DFlush = .center,
    interpolation: Pm3DInterpolate = .{ .x = 1, .y = 1 },
    border: bool = false,
};

pub const Options = struct {
    width: u32 = 600,
    height: u32 = 400,
    term: []const u8 = "qt",
    gnuplot: []const u8 = "gnuplot.exe",
    pm3d: Pm3D = .{},
};

pub fn init(io: Io, allocator: std.mem.Allocator, config: Options) Figure3D {
    return Figure3D{
        .width = config.width,
        .height = config.height,
        .term = config.term,
        .gnuplot = config.gnuplot,
        .pm3d = config.pm3d,

        .io = io,
        .allocator = allocator,
    };
}

pub fn deinit(self: *Figure3D) void {
    self.data.deinit(self.allocator);
    self.options.deinit(self.allocator);
    self.clauses.deinit(self.allocator);
    self.* = undefined;
}

pub const PlotOptions = struct {
    label: ?[]const u8 = null,
    color: ?[]const u8 = null,
    linewidth: f32 = 1.0,
    linetype: u32 = 1,
    points: bool = false,
    pointsize: f64 = 1.5,
    pointstyle: u8 = 7,
    pointinterval: f64 = 2.0,
    pointnumber: f64 = -1.0,
};

pub fn plot(self: *Figure3D, x_: anytype, y_: anytype, z_: anytype, option: PlotOptions) !void {
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;
    const z = if (comptime Utils.check_vector(@TypeOf(z_))) try Utils.VectorToArray(z_) else z_;

    if (!Utils.check_type(x) | !Utils.check_type(y) | !Utils.check_type(z)) {
        return error.GnuplotMismatchDataType;
    }
    if ((x.len != y.len) | (x.len != z.len)) return error.LengthMismatch;

    const id = self.series_count;
    const a = self.allocator;

    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y, z) |xi, yi, zi| {
        try self.data.print(a, "{d} {d} {d}\n", .{ xi, yi, zi });
    }
    try self.data.appendSlice(a, "EOD\n");

    const style = if (option.points) "linespoints" else "lines";

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2:3 with {s} lw {d} dt {d}", .{ id, style, option.linewidth, option.linetype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.points) try self.clauses.print(a, " pt {d} ps {d} pointinterval {d}", .{ option.pointstyle, option.pointsize, option.pointinterval });
    if (option.pointnumber > 0) try self.clauses.print(a, " pointnumber {d}", .{option.pointnumber});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}

pub const BarOptions = struct {
    boxwidth: f64 = 0.5,
    alpha: f64 = 0.5,
    border: bool = false,
    color: ?[]const u8 = null,
    label: ?[]const u8 = null,
    ticks: ?[]const []const u8 = null,
};

pub fn bar(self: *Figure3D, data_: anytype, option: BarOptions) !void {
    const data = if (comptime Utils.check_vector(@TypeOf(data_))) try Utils.VectorToArray(data_) else data_;
    if (!Utils.check_type(data)) {
        return error.GnuplotMismatchDataType;
    }

    const id = self.series_count;
    const a = self.allocator;

    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (1..(data.len + 1), data) |xi, yi| {
        try self.data.print(a, "{d} {d}\n", .{ xi, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2 with boxes", .{id});
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    if (option.ticks) |ticks| {
        try self.options.appendSlice(a, "set xtics(");
        for (1..(ticks.len + 1), ticks) |i, t| {
            try self.options.print(a, "'{s}' {d}", .{ t, i });
            if (i != ticks.len) try self.options.appendSlice(a, ",");
        }
        try self.options.appendSlice(a, ")\n");
    }
    try self.options.appendSlice(a, "set style data boxes\n");
    try self.options.print(a, "set boxwidth {d}\n", .{option.boxwidth});
    try self.options.print(a, "set style fill solid {d} ", .{option.alpha});
    if (option.border) {
        try self.options.appendSlice(a, "border\n");
    } else {
        try self.options.appendSlice(a, "\n");
    }

    self.series_count += 1;
}

pub const ScatterOptions = struct {
    label: ?[]const u8 = null,
    color: ?[]const u8 = null,
    pointsize: f32 = 1.0,
    pointtype: u32 = 7,
};
pub fn scatter(self: *Figure3D, x_: anytype, y_: anytype, z_: anytype, option: ScatterOptions) !void {
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;
    const z = if (comptime Utils.check_vector(@TypeOf(z_))) try Utils.VectorToArray(z_) else z_;

    if (!Utils.check_type(x) | !Utils.check_type(y) | !Utils.check_type(z)) {
        return error.GnuplotMismatchDataType;
    }
    if ((x.len != y.len) | (x.len != z.len)) return error.LengthMismatch;

    const id = self.series_count;
    const a = self.allocator;

    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y, z) |xi, yi, zi| {
        try self.data.print(a, "{d} {d} {d}\n", .{ xi, yi, zi });
    }
    try self.data.appendSlice(a, "EOD\n");

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2:3 with points ps {d} pt {d}", .{ id, option.pointsize, option.pointtype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}

const LabelOptions = struct {
    font: []const u8 = "Sans",
    fontsize: u32 = 14,
    offset_x: i32 = 0,
    offset_y: i32 = 0,
    offset_z: i32 = 0,
    color: []const u8 = "black",
};

pub fn xlabel(self: *Figure3D, label: []const u8, option: LabelOptions) !void {
    try self.options.print(self.allocator, "set xlabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color });
}
pub fn ylabel(self: *Figure3D, label: []const u8, option: LabelOptions) !void {
    try self.options.print(self.allocator, "set ylabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color });
}
pub fn zlabel(self: *Figure3D, label: []const u8, option: LabelOptions) !void {
    try self.options.print(self.allocator, "set ylabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color });
}

pub fn xlim(self: *Figure3D, min: f64, max: f64) !void {
    try self.options.print(self.allocator, "set xrange [{d}:{d}]\n", .{ min, max });
}
pub fn ylim(self: *Figure3D, min: f64, max: f64) !void {
    try self.options.print(self.allocator, "set yrange [{d}:{d}]\n", .{ min, max });
}
pub fn zlim(self: *Figure3D, min: f64, max: f64) !void {
    try self.options.print(self.allocator, "set zrange [{d}:{d}]\n", .{ min, max });
}

pub fn xreverse(self: *Figure3D) !void {
    try self.options.appendSlice(self.allocator, "set xrange [*:*] reverse\n");
}

pub fn yreverse(self: *Figure3D) !void {
    try self.options.appendSlice(self.allocator, "set yrange [*:*] reverse\n");
}
pub fn zreverse(self: *Figure3D) !void {
    try self.options.appendSlice(self.allocator, "set yrange [*:*] reverse\n");
}

pub fn axis(self: *Figure3D, state: []const u8) !void {
    if (std.mem.eql(u8, state, "off")) {
        try self.options.appendSlice(self.allocator, "unset xtics\n");
        try self.options.appendSlice(self.allocator, "unset ytics\n");
        try self.options.appendSlice(self.allocator, "unset xlabel\n");
        try self.options.appendSlice(self.allocator, "unset ylabel\n");
        try self.options.appendSlice(self.allocator, "unset border\n");
        try self.options.appendSlice(self.allocator, "unset xzeroaxis\n");
        try self.options.appendSlice(self.allocator, "unset yzeroaxis\n");
    } else if (std.mem.eql(u8, state, "off-labels")) {
        try self.options.appendSlice(self.allocator, "unset xlabel\n");
        try self.options.appendSlice(self.allocator, "unset ylabel\n");
    } else if (std.mem.eql(u8, state, "off-ticks")) {
        try self.options.appendSlice(self.allocator, "unset xtics\n");
        try self.options.appendSlice(self.allocator, "unset ytics\n");
    } else if (std.mem.eql(u8, state, "off-border")) {
        try self.options.appendSlice(self.allocator, "unset border\n");
    }
}

pub fn grid(self: *Figure3D) !void {
    try self.options.print(self.allocator, "set grid\n", .{});
}

pub const Output = union(enum) {
    window,
    file: []const u8,
};

fn build(self: *const Figure3D, output: Output) ![]u8 {
    if (self.clauses.items.len == 0) return error.EmptyFigure;

    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    switch (output) {
        .window => try out.print(a, "set terminal {s} size {d}, {d}\n", .{
            self.term, self.width, self.height,
        }),
        .file => |path| {
            const t = try fileTerm(path);
            if (t.inches) {
                const dpi: f32 = 100.0;
                const w = @as(f32, @floatFromInt(self.width)) / dpi;
                const h = @as(f32, @floatFromInt(self.height)) / dpi;
                try out.print(a, "set terminal {s} size {d}, {d}\n", .{ t.term, w, h });
            } else {
                try out.print(a, "set terminal {s} size {d}, {d}\n", .{ t.term, self.width, self.height });
            }
            try out.print(a, "set output '{s}'\n", .{path});
        },
    }

    try out.appendSlice(a, "reset\n");
    try out.appendSlice(a, self.options.items);
    try out.appendSlice(a, self.data.items);
    if (self.pm3d.hidden3d) {
        try out.appendSlice(a, "set hidden3d\n");
    } else {
        try out.appendSlice(a, "unset hidden3d\n");
    }
    try out.appendSlice(a, "splot ");
    try out.appendSlice(a, self.clauses.items);
    try out.append(a, '\n');

    return out.toOwnedSlice(a);
}

fn setPm3d(self: *Figure3D) !void {
    try self.options.print(self.allocator, "set pm3d at {s}\n", .{switch (self.pm3d.at) {
        .s => "s",
        .b => "b",
        .t => "t",
    }});
}

fn run(self: *const Figure3D, script: []const u8, persist: bool) !void {
    const argv: []const []const u8 = if (persist) &.{ self.gnuplot, "-persist" } else &.{self.gnuplot};

    var child = try std.process.spawn(self.io, .{
        .argv = argv,
        .stdin = .pipe,
        .stdout = .inherit,
        .stderr = .inherit,
    });
    {
        errdefer child.kill(self.io);

        const stdin = child.stdin orelse return error.MissingStdinPipe;

        var buf: [4096]u8 = undefined;
        var w = stdin.writer(self.io, &buf);
        try w.interface.writeAll(script);
        try w.flush();

        stdin.close(self.io);
        child.stdin = null;
    }

    const term = try child.wait(self.io);
    switch (term) {
        .exited => |code| if (code != 0) return error.GnuplotFailed,
        else => return error.GnuplotFailed,
    }
}

pub fn show(self: *Figure3D) !void {
    const script = try self.build(.window);
    defer self.allocator.free(script);
    try self.run(script, true);
    self.clear();
}

pub fn savefig(self: *Figure3D, path: []const u8) !void {
    const script = try self.build(.{ .file = path });
    defer self.allocator.free(script);
    try self.run(script, false);
    self.clear();
}

pub fn clear(self: *Figure3D) void {
    self.data.clearRetainingCapacity();
    self.options.clearRetainingCapacity();
    self.clauses.clearRetainingCapacity();
    self.series_count = 0;
}

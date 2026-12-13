const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const Utils = @import("utils.zig");

const FileTerm = @import("files.zig").FileTerm;
const file_terms = @import("files.zig").file_terms;
const fileTerm = @import("files.zig").fileTerm;

// Figure3D
// figure struct for instantiating the gnuplot backend
pub const Figure3D = @This();

// IO and Allocator
io: Io,
allocator: std.mem.Allocator,

// Initalization Options
width: u32,
height: u32,
term: []const u8,
gnuplot: []const u8,
font: ?[]const u8,
enhanced: bool,

pm3d: Pm3D,

// Global Figure Options
xmin_val: ?f64 = null,
xmax_val: ?f64 = null,
ymin_val: ?f64 = null,
ymax_val: ?f64 = null,
zmin_val: ?f64 = null,
zmax_val: ?f64 = null,

title_str: ?[]const u8 = null,
axis_str: ?[]const u8 = null,
datafile_sep: []const u8,

xreverse_val: bool = false,
yreverse_val: bool = false,
zreverse_val: bool = false,
grid_val: bool = false,

// NOTE: Dynamic Ones
xlabel_str: ?[]u8 = null,
ylabel_str: ?[]u8 = null,
zlabel_str: ?[]u8 = null,


// Bar
ticks: ?[]const []const u8 = null,

// Plotting and Data Handles
data: std.ArrayList(u8) = .empty,
cmds: std.ArrayList(u8) = .empty,
clauses: std.ArrayList(u8) = .empty,
series_count: usize = 0,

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

// Figure Initialization Options
pub const Options = struct {
    width: u32 = 1024,
    height: u32 = 750,
    term: []const u8 = switch (builtin.os.tag) {
        .windows => "windows",
        .linux => "qt",
        .macos => "aqua",
        else => "qt",
    },
    gnuplot: []const u8 = "gnuplot",
    font: ?[]const u8 = null,
    enhanced_font: bool = true,
    delimiter: []const u8 = " ",
    pm3d: Pm3D = .{},
};

/// Initialize The Figure Handle
/// @param io: std.Io
/// @param allocator: std.mem.Allocator
/// @param config: .{
///     width: Figure Width [1024]
///     height: Figure Height [750]
///     term: Gnuplot Terminal [os dependent]
///     font: Title Font ([]const u8 | null) [null]
///     gnuplot: Gnuplot Path ["gnuplot"]
///     delimiter: Data file delimiter [" "]
///     pm3d: Pm3D options
/// }
/// @returns Figure3D
pub fn init(io: Io, allocator: std.mem.Allocator, config: Options) Figure3D {
    return Figure3D{
        .width = config.width,
        .height = config.height,
        .term = config.term,
        .gnuplot = config.gnuplot,
        .font = config.font,
        .enhanced = config.enhanced_font,
        .datafile_sep = config.delimiter,
        .pm3d = config.pm3d,

        .io = io,
        .allocator = allocator,
    };
}

/// Deinitialize The Figure Handle
/// removes session related instructions
/// removes passed data
/// removes passed configuration
/// removes passed commands
/// @returns void
pub fn deinit(self: *Figure3D) void {
    // Commands Arrays
    self.data.deinit(self.allocator);
    self.cmds.deinit(self.allocator);
    self.clauses.deinit(self.allocator);

    // Dynamic Options
    if (self.xlabel_str) |xlab| {
        self.allocator.free(xlab);
        self.xlabel_str = null;
    }
    if (self.ylabel_str) |ylab| {
        self.allocator.free(ylab);
        self.ylabel_str = null;
    }
    if (self.zlabel_str) |zlab| {
        self.allocator.free(zlab);
        self.zlabel_str = null;
    }
    self.* = undefined;
}

// Backend Handlers
pub const Output = union(enum) {
    window,
    file: []const u8,
};

pub fn buildBody(self: *const Figure3D) ![]u8 {
    if (self.clauses.items.len == 0) return error.EmptyFigure;

    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    // Options
    if (self.xlabel_str) |xlab| {
        try out.appendSlice(a, xlab);
    }
    if (self.ylabel_str) |ylab| {
        try out.appendSlice(a, ylab);
    }
    if (self.zlabel_str) |zlab| {
        try out.appendSlice(a, zlab);
    }
    if (self.xreverse_val) {
        try out.appendSlice(a, "set xrange [*:*] reverse\n");
    }
    if (self.yreverse_val) {
        try out.appendSlice(a, "set yrange [*:*] reverse\n");
    }
    if (self.zreverse_val) {
        try out.appendSlice(a, "set zrange [*:*] reverse\n");
    }
    if (self.xmin_val) |xmin| if (self.xmax_val) |xmax| {
        try out.print(a, "set xrange [{d}:{d}]\n", .{ xmin, xmax });
    };
    if (self.ymin_val) |ymin| if (self.ymax_val) |ymax| {
        try out.print(a, "set yrange [{d}:{d}]\n", .{ ymin, ymax });
    };
    if (self.zmin_val) |zmin| if (self.zmax_val) |zmax| {
        try out.print(a, "set zrange [{d}:{d}]\n", .{ zmin, zmax });
    };
    if (self.axis_str) |ax| {
        try out.appendSlice(a, ax);
    }
    if (self.grid_val) {
        try out.appendSlice(a, "set grid\n");
    }
    if (self.title_str) |t| {
        try out.print(a, "set title '{s}'", .{t});
        if (self.font) |f| try out.print(a, " font '{s}'\n", .{f}) else try out.appendSlice(a, "\n");
    }

    // Commands
    try out.appendSlice(a, self.cmds.items);

    // Data
    try out.appendSlice(a, self.data.items);

    // Hidden 3D
    if (self.pm3d.hidden3d) {
        try out.appendSlice(a, "set hidden3d\n");
    } else {
        try out.appendSlice(a, "unset hidden3d\n");
    }

    // Ticks
    if (self.ticks) |ticks| {
        try out.appendSlice(a, "set xtics(");
        for (1..(ticks.len + 1), ticks) |i, t| {
            try out.print(a, "'{s}' {d}", .{ t, i });
            if (i != ticks.len) try out.appendSlice(a, ",");
        }
        try out.appendSlice(a, ")\n");
    }

    // Clauses
    try out.appendSlice(a, "splot ");
    try out.appendSlice(a, self.clauses.items);
    try out.append(a, '\n');

    return out.toOwnedSlice(a);
}

pub fn build(self: *const Figure3D, output: Output) ![]u8 {
    const body = try self.buildBody();
    defer self.allocator.free(body);

    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    try out.appendSlice(a, "reset\n");
    try out.print(a, "set datafile separator '{s}'\n", .{self.datafile_sep});
    switch (output) {
        .window => {
            try out.print(a, "set terminal {s} size {d}, {d}", .{
                self.term,
                self.width,
                self.height,
            });
            if (self.enhanced) try out.appendSlice(a, " enhanced\n") else try out.appendSlice(a, "\n");
        },
        .file => |path| {
            const t = try fileTerm(path);
            if (t.inches) {
                const dpi: f32 = 100.0;
                const w = @as(f32, @floatFromInt(self.width)) / dpi;
                const h = @as(f32, @floatFromInt(self.height)) / dpi;
                try out.print(a, "set terminal {s} size {d}, {d}", .{ t.term, w, h });
            } else {
                try out.print(a, "set terminal {s} size {d}, {d}", .{ t.term, self.width, self.height });
            }
            if (self.font) |f| try out.print(a, " enhanced font '{s}'\n", .{f}) else try out.appendSlice(a, "\n");
            try out.print(a, "set output '{s}'\n", .{path});
        },
    }

    try out.appendSlice(a, body);
    return out.toOwnedSlice(a);
}

fn setPm3d(self: *Figure3D) !void {
    try self.cmds.print(self.allocator, "set pm3d at {s}\n", .{switch (self.pm3d.at) {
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

pub fn dump(self: *Figure3D, path: []const u8) !void {
    const cwd = std.Io.Dir.cwd();

    const file = try cwd.createFile(self.io, path, .{});
    defer file.close(self.io);

    var buffer: [4096]u8 = undefined;
    var writter = file.writerStreaming(self.io, &buffer);
    const w = &writter.interface;

    const script = try self.build(.window);
    defer self.allocator.free(script);

    try w.writeAll(script);
    try w.flush();
}

/// Show Figure
/// cleans all commands, configurations and data from the figure handle
pub fn show(self: *Figure3D) !void {
    const script = try self.build(.window);
    defer self.allocator.free(script);
    try self.run(script, true);
    self.clear();
}

/// Saves Figure
/// cleans all commands, configurations and data from the figure handle
/// @param: path [[]const u8]
/// Supported files: png, jpg, jpeg, gif, svg, pdf, eps
pub fn savefig(self: *Figure3D, path: []const u8) !void {
    const script = try self.build(.{ .file = path });
    defer self.allocator.free(script);
    try self.run(script, false);
    self.clear();
}

/// Clears Figure
/// cleans all commands, configurations and data from the figure handle
pub fn clear(self: *Figure3D) void {
    self.data.clearRetainingCapacity();
    self.cmds.clearRetainingCapacity();
    self.clauses.clearRetainingCapacity();
    self.series_count = 0;
}

// Commands Directly
pub fn command(self: *Figure3D, comptime fmt: []const u8, args: anytype) !void {
    try self.cmds.print(self.allocator, fmt, args);
}

// Options
//
// Labels
const LabelOptions = struct {
    font: []const u8 = "Sans",
    fontsize: u32 = 14,
    offset_x: i32 = 0,
    offset_y: i32 = 0,
    offset_z: i32 = 0,
    color: []const u8 = "black",
};

pub fn xlabel(self: *Figure3D, label: []const u8, option: LabelOptions) void {
    if (self.xlabel_str) |xlab| {
        self.allocator.free(xlab);
        self.xlabel_str = null;
    }
    self.xlabel_str = self.allocator.print(
        "set xlabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n",
        .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color },
    ) catch |err| {
        if (std.debug.runtime_safety) {
            std.debug.print("xlabel: failed to build label: {s}\n", .{@errorName(err)});
        }
        return;
    };
}
pub fn ylabel(self: *Figure3D, label: []const u8, option: LabelOptions) void {
    if (self.ylabel_str) |ylab| {
        self.allocator.free(ylab);
        self.ylabel_str = null;
    }
    self.ylabel_str = self.allocator.print(
        "set ylabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n",
        .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color },
    ) catch |err| {
        if (std.debug.runtime_safety) {
            std.debug.print("ylabel: failed to build label: {s}\n", .{@errorName(err)});
        }
        return;
    };
}
pub fn zlabel(self: *Figure3D, label: []const u8, option: LabelOptions) void {
    if (self.zlabel_str) |zlab| {
        self.allocator.free(zlab);
        self.zlabel_str = null;
    }
    self.zlabel_str = self.allocator.print(
        "set zlabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n",
        .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color },
    ) catch |err| {
        if (std.debug.runtime_safety) {
            std.debug.print("zlabel: failed to build label: {s}\n", .{@errorName(err)});
        }
        return;
    };
}

// Limits

/// Set X axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn xlim(self: *Figure3D, min: f64, max: f64) void {
    self.xmin_val = min;
    self.xmax_val = max;
}

/// Set Y axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn ylim(self: *Figure3D, min: f64, max: f64) void {
    self.ymin_val = min;
    self.ymax_val = max;
}

/// Set Z axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn zlim(self: *Figure3D, min: f64, max: f64) void {
    self.zmin_val = min;
    self.zmax_val = max;
}

// Axes Reverse

/// Reverse X axis
pub fn xreverse(self: *Figure3D) void {
    self.xreverse_val = true;
}

/// Reverse Y axis
pub fn yreverse(self: *Figure3D) void {
    self.yreverse_val = true;
}

/// Reverse Z axis
pub fn zreverse(self: *Figure3D) void {
    self.zreverse_val = true;
}

/// Axis State
/// @param state:
///         "off": no axis
///         "off-labels": no axis labels
///         "off-ticks": no axis ticks
///         "off-border": no fig border
pub fn axis(self: *Figure3D, state: []const u8) void {
    if (std.mem.eql(u8, state, "off")) {
        self.axis_str = "unset xtics\nunset ytics\nunset xlabel\nunset ylabel\nunset border\nunset xzeroaxis\nunset yzeroaxis\n";
    } else if (std.mem.eql(u8, state, "off-labels")) {
        self.axis_str = "unset xlabel\nunset ylabel\n";
    } else if (std.mem.eql(u8, state, "off-ticks")) {
        self.axis_str = "unset xtics\nunset ytics\n";
    } else if (std.mem.eql(u8, state, "off-border")) {
        self.axis_str = "unset border\n";
    }
}

/// Figure Grid
pub fn grid(self: *Figure3D) void {
    self.grid_val = true;
}

/// Figure Title
/// @param t: title [[]const u8]
pub fn title(self: *Figure3D, t: []const u8) void {
    self.title_str = t;
}

// Plotting Functions
//
// Line Plot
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

/// Line Plotting
/// @param x_: float or int array (supports SIMD @Vector for f64)
/// @param y_: float or int array (supports SIMD @Vector for f64)
/// @param z_: float or int array (supports SIMD @Vector for f64)
/// @param option: .{
///     label: plot label ([]const u8 | null) [null]
///     color: plot color ([]const u8 | null) [null] (eg: #0000ffef)
///     linewidth: plot line width [1.0]
///     linetype: plot line type [1]
///     points: plot points with lines [false]
///     pointsize: points size [1.5]
///     pointstyle: points style [7]
///     pointinterval: data intervals for plotting points [2.0]
///     pointnumber: number of points to plot [-1.0 (automatic)]
/// }
/// @returns error|void
pub fn plot(self: *Figure3D, x_: anytype, y_: anytype, z_: anytype, option: PlotOptions) !void {
    // Checks
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;
    const z = if (comptime Utils.check_vector(@TypeOf(z_))) try Utils.VectorToArray(z_) else z_;
    if (!Utils.check_type(@TypeOf(x)) | !Utils.check_type(@TypeOf(y)) | !Utils.check_type(@TypeOf(z))) {
        return error.GnuplotMismatchDataType;
    }
    if ((x.len != y.len) | (x.len != z.len)) return error.LengthMismatch;

    // ID
    const id = self.series_count;
    const a = self.allocator;

    // Add Data to Figure Handle
    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y, z) |xi, yi, zi| {
        try self.data.print(a, "{d} {d} {d}\n", .{ xi, yi, zi });
    }
    try self.data.appendSlice(a, "EOD\n");

    const style = if (option.points) "linespoints" else "lines";

    // Add Clauses for Line Plot
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "splot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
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

// Bar Plot
pub const BarOptions = struct {
    boxwidth: f64 = 0.5,
    alpha: f64 = 0.5,
    border: bool = false,
    color: ?[]const u8 = null,
    label: ?[]const u8 = null,
    ticks: ?[]const []const u8 = null,
};

pub fn bar(self: *Figure3D, data_: anytype, option: BarOptions) !void {
    // Checks
    const data = if (comptime Utils.check_vector(@TypeOf(data_))) try Utils.VectorToArray(data_) else data_;
    if (!Utils.check_type(@TypeOf(data))) {
        return error.GnuplotMismatchDataType;
    }

    // ID and Allocator
    const id = self.series_count;
    const a = self.allocator;

    // Data Handling
    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (1..(data.len + 1), data) |xi, yi| {
        try self.data.print(a, "{d} {d}\n", .{ xi, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    // Clauses
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "splot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2 with boxes", .{id});
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    if (option.ticks) |ticks| {
        try self.cmds.appendSlice(a, "set xtics(");
        for (1..(ticks.len + 1), ticks) |i, t| {
            try self.cmds.print(a, "'{s}' {d}", .{ t, i });
            if (i != ticks.len) try self.cmds.appendSlice(a, ",");
        }
        try self.cmds.appendSlice(a, ")\n");
    }
    try self.cmds.appendSlice(a, "set style data boxes\n");
    try self.cmds.print(a, "set boxwidth {d}\n", .{option.boxwidth});
    try self.cmds.print(a, "set style fill solid {d} ", .{option.alpha});
    if (option.border) {
        try self.cmds.appendSlice(a, "border\n");
    } else {
        try self.cmds.appendSlice(a, "\n");
    }

    self.series_count += 1;
}

// Scatter Plot
pub const ScatterOptions = struct {
    label: ?[]const u8 = null,
    color: ?[]const u8 = null,
    pointsize: f32 = 1.0,
    pointtype: u32 = 7,
};
pub fn scatter(self: *Figure3D, x_: anytype, y_: anytype, z_: anytype, option: ScatterOptions) !void {
    // Checks
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;
    const z = if (comptime Utils.check_vector(@TypeOf(z_))) try Utils.VectorToArray(z_) else z_;
    if (!Utils.check_type(@TypeOf(x)) | !Utils.check_type(@TypeOf(y)) | !Utils.check_type(@TypeOf(z))) {
        return error.GnuplotMismatchDataType;
    }
    if ((x.len != y.len) | (x.len != z.len)) return error.LengthMismatch;

    // ID and Allocator
    const id = self.series_count;
    const a = self.allocator;

    // Data Handling
    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y, z) |xi, yi, zi| {
        try self.data.print(a, "{d} {d} {d}\n", .{ xi, yi, zi });
    }
    try self.data.appendSlice(a, "EOD\n");

    // Clauses
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "splot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2:3 with points ps {d} pt {d}", .{ id, option.pointsize, option.pointtype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}

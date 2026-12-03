const std = @import("std");
const Io = std.Io;
const Utils = @import("utils.zig");

const FileTerm = @import("files.zig").FileTerm;
const file_terms = @import("files.zig").file_terms;
const fileTerm = @import("files.zig").fileTerm;

// Figure
// figure struct for instantiating the gnuplot backend
pub const Figure = @This();

// Figure Fields
width: u32,
height: u32,
term: []const u8,
gnuplot: []const u8,
font: ?[]const u8,
data: std.ArrayList(u8) = .empty,
options: std.ArrayList(u8) = .empty,
clauses: std.ArrayList(u8) = .empty,
series_count: usize = 0,
io: Io,
allocator: std.mem.Allocator,

// Figure Options
pub const Options = struct {
    width: u32 = 600,
    height: u32 = 400,
    term: []const u8 = "qt",
    gnuplot: []const u8 = "gnuplot",
    font: ?[]const u8 = null,
};

/// Initialize The Figure Handle
/// @param io: std.Io
/// @param allocator: std.mem.Allocator
/// @param config: .{
///     width: Figure Width [600]
///     height: Figure Height [400]
///     term: Gnuplot Terminal ["qt"]
///     font: Title Font ([]const u8 | null) [null]
///     gnuplot: Gnuplot Path ["gnuplot"]
/// }
/// @returns Figure
pub fn init(io: Io, allocator: std.mem.Allocator, config: Options) Figure {
    return Figure{
        .width = config.width,
        .height = config.height,
        .term = config.term,
        .gnuplot = config.gnuplot,
        .font = config.font,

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
pub fn deinit(self: *Figure) void {
    self.data.deinit(self.allocator);
    self.options.deinit(self.allocator);
    self.clauses.deinit(self.allocator);
    self.* = undefined;
}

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
pub fn plot(self: *Figure, x_: anytype, y_: anytype, option: PlotOptions) !void {
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;

    if (!Utils.check_type(x) | !Utils.check_type(y)) {
        return error.GnuplotMismatchDataType;
    }
    if (x.len != y.len) return error.LengthMismatch;

    const id = self.series_count;
    const a = self.allocator;

    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y) |xi, yi| {
        try self.data.print(a, "{d} {d}\n", .{ xi, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    const style = if (option.points) "linespoints" else "lines";

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2 with {s} lw {d} dt {d}", .{ id, style, option.linewidth, option.linetype });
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

/// Line Plotting from File
/// @param path: file path for data (supports gnuplot supported files)
/// @param x_index: x index (x column for plotting)
/// @param y_index: y index (y column for plotting)
/// @param header: to ignore the header
/// @param delimeter: delimiter used to seperate data points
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
pub fn plotFile(self: *Figure, path: []const u8, x_index: usize, y_index: usize, header: bool, delimiter: []const u8, option: PlotOptions) !void {
    const a = self.allocator;
    try self.options.print(a, "set datafile separator '{s}'\n", .{delimiter});
    const skip = if (header) "every ::1" else "";

    const style = if (option.points) "linespoints" else "lines";
    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "'{s}' {s} using {d}:{d} with {s} lw {d} dt {d}", .{ path, skip, x_index, y_index, style, option.linewidth, option.linetype });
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

// Bar Plotting
pub const BarOptions = struct {
    boxwidth: f64 = 0.5,
    alpha: f64 = 0.5,
    border: bool = false,
    color: ?[]const u8 = null,
    label: ?[]const u8 = null,
    ticks: ?[]const []const u8 = null,
};

/// Bar Plotting
/// @param data_: float or int array (supports SIMD @Vector for f64)
/// @param option: .{
///     label: plot label ([]const u8 | null) [null]
///     color: plot color ([]const u8 | null) [null] (eg: #0000ffef)
///     boxwidth: bar width [0.5]
///     alpha: bar color alpha [0.5]
///     border: whether to add border to the bars [false]
///     ticks: points size ([]const []const u8 | null) [null]
/// }
/// @returns error|void
pub fn bar(self: *Figure, data_: anytype, option: BarOptions) !void {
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
/// Bar Plotting from File
/// @param path: file path for data (supports gnuplot supported files)
/// @param data_index: data column for plotting
/// @param header: to ignore the header
/// @param delimeter: delimiter used to seperate data points
/// @param option: .{
///     label: plot label ([]const u8 | null) [null]
///     color: plot color ([]const u8 | null) [null] (eg: #0000ffef)
///     boxwidth: bar width [0.5]
///     alpha: bar color alpha [0.5]
///     border: whether to add border to the bars [false]
///     ticks: points size ([]const []const u8 | null) [null]
/// }
/// @returns error|void
pub fn barFile(self: *Figure, path: []const u8, data_index: usize, header: bool, delimiter: []const u8, option: BarOptions) !void {
    const a = self.allocator;
    try self.options.print(a, "set datafile separator '{s}'\n", .{delimiter});
    const skip = if (header) "every ::1" else "";

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "'{s}' {s} using {d} with boxes", .{ path, skip, data_index });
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

// Scatter Plot
pub const ScatterOptions = struct {
    label: ?[]const u8 = null,
    color: ?[]const u8 = null,
    pointsize: f32 = 1.0,
    pointtype: u32 = 7,
};
pub fn scatter(self: *Figure, x_: anytype, y_: anytype, option: ScatterOptions) !void {
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) try Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) try Utils.VectorToArray(y_) else y_;

    if (!Utils.check_type(x) | !Utils.check_type(y)) {
        return error.GnuplotMismatchDataType;
    }
    if (x.len != y.len) return error.LengthMismatch;

    const id = self.series_count;
    const a = self.allocator;

    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (x, y) |xi, yi| {
        try self.data.print(a, "{d} {d}\n", .{ xi, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2 with points ps {d} pt {d}", .{ id, option.pointsize, option.pointtype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}
pub fn scatterFile(self: *Figure, path: []const u8, x_index: usize, y_index: usize, header: bool, delimiter: []const u8, option: ScatterOptions) !void {
    const a = self.allocator;

    try self.options.print(a, "set datafile separator '{s}'\n", .{delimiter});
    const skip = if (header) "every ::1" else "";
    if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "'{s}' {s} using {d}:{d} with points ps {d} pt {d}", .{ path, skip, x_index, y_index, option.pointsize, option.pointtype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}

pub const ImageConfig = struct {
    rgbformulae: [3]u32 = [_]u32{ 33, 13, 10 },
    cblabel: ?[]const u8 = null,
    title: ?[]const u8 = null,
};

pub fn imshow(self: *Figure, image_: anytype, width: usize, height: usize, options: ImageConfig) !void {
    const image = if (comptime Utils.check_vector(@TypeOf(image_))) try Utils.VectorToArray(image_) else image_;

    var ext: ?[]const u8 = null;
    if (comptime Utils.is_string(@TypeOf(image))) {
        const file = fileTerm(image) catch FileTerm{ .ext = "null", .inches = false, .term = "null" };
        ext = file.ext;
        if (std.mem.eql(u8, ext.?, "null")) {
            return error.MismatchImageFileType;
        }
        const a = self.allocator;

        if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");

        try self.options.print(a, "set palette rgbformulae {d},{d},{d}\n", .{ options.rgbformulae[0], options.rgbformulae[1], options.rgbformulae[2] });
        try self.options.print(a, "set cbrange [*:*]\n", .{});
        if (options.cblabel) |l| try self.options.print(a, "set cblabel '{s}'\n", .{l});
        try self.options.print(a, "set colorbox\n", .{});
        try self.options.print(a, "unset key\n", .{});
        try self.options.print(a, "set size ratio -1\n", .{});

        try self.clauses.print(a, "'{s}' binary filetype={s} with rgbimage", .{ image, ext.? });
        if (options.title) |t| {
            try self.clauses.print(a, " title '{s}'", .{t});
        } else {
            try self.clauses.appendSlice(a, " notitle");
        }
    } else {
        if (!Utils.check_type(image)) {
            return error.MismatchImageDataType;
        }
        const id = self.series_count;
        const a = self.allocator;

        var min_c: f64 = std.math.inf(f64);
        var max_c: f64 = -std.math.inf(f64);

        try self.data.print(a, "$d{d} << EOD\n", .{id});
        for (0..height) |y| {
            for (0..width) |x| {
                const index = width * y + x;
                const value = image[index];
                if (value <= min_c) min_c = value;
                if (value >= max_c) max_c = value;
                try self.data.print(a, "{d} ", .{value});
            }
            try self.data.print(a, "\n", .{});
        }
        try self.data.appendSlice(a, "EOD\n");
        if (self.clauses.items.len > 0) try self.clauses.appendSlice(a, ", ");

        if (min_c == max_c) {
            min_c -= 0.5;
            max_c += 0.5;
        }

        try self.options.print(a, "set palette rgbformulae {d},{d},{d}\n", .{ options.rgbformulae[0], options.rgbformulae[1], options.rgbformulae[2] });
        try self.options.print(a, "set cbrange [*:*]\n", .{});
        if (options.cblabel) |l| try self.options.print(a, "set cblabel '{s}'\n", .{l});
        try self.options.print(a, "set colorbox\n", .{});
        try self.options.print(a, "unset key\n", .{});
        try self.options.print(a, "set size ratio -1\n", .{});
        try self.clauses.print(a, "$d{d} matrix with image", .{id});
        if (options.title) |t| {
            try self.clauses.print(a, " title '{s}'", .{t});
        } else {
            try self.clauses.appendSlice(a, " notitle");
        }

        self.series_count += 1;
    }
}

// Labels
const LabelOptions = struct {
    font: []const u8 = "Sans",
    fontsize: u32 = 14,
    offset_x: i32 = 0,
    offset_y: i32 = 0,
    color: []const u8 = "black",
};

pub fn xlabel(self: *Figure, label: []const u8, option: LabelOptions) !void {
    try self.options.print(self.allocator, "set xlabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color });
}
pub fn ylabel(self: *Figure, label: []const u8, option: LabelOptions) !void {
    try self.options.print(self.allocator, "set ylabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color });
}

// Limits

/// Set X axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn xlim(self: *Figure, min: f64, max: f64) !void {
    try self.options.print(self.allocator, "set xrange [{d}:{d}]\n", .{ min, max });
}

/// Set Y axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn ylim(self: *Figure, min: f64, max: f64) !void {
    try self.options.print(self.allocator, "set yrange [{d}:{d}]\n", .{ min, max });
}

// Axes Reverse

/// Reverse X axis
pub fn xreverse(self: *Figure) !void {
    try self.options.appendSlice(self.allocator, "set xrange [*:*] reverse\n");
}

/// Reverse Y axis
pub fn yreverse(self: *Figure) !void {
    try self.options.appendSlice(self.allocator, "set yrange [*:*] reverse\n");
}

/// Axis State
/// @param state:
///         "off": no axis
///         "off-labels": no axis labels
///         "off-ticks": no axis ticks
///         "off-border": no fig border
pub fn axis(self: *Figure, state: []const u8) !void {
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

/// Figure Grid
pub fn grid(self: *Figure) !void {
    try self.options.print(self.allocator, "set grid\n", .{});
}

/// Figure Title
/// @param t: title [[]const u8]
pub fn title(self: *Figure, t: []const u8) !void {
    try self.options.print(self.allocator, "set title '{s}'", .{t});
    if (self.font) |f| try self.options.print(self.allocator, " font '{s}'\n", .{f}) else try self.options.appendSlice(self.allocator, "\n");
}

// Backend Handlers

pub const Output = union(enum) {
    window,
    file: []const u8,
};

pub fn build(self: *const Figure, output: Output) ![]u8 {
    if (self.clauses.items.len == 0) return error.EmptyFigure;

    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    switch (output) {
        .window => {
            try out.print(a, "set terminal {s} size {d}, {d}\n", .{
                self.term,
                self.width,
                self.height,
            });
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

    try out.appendSlice(a, "reset\n");
    try out.appendSlice(a, self.options.items);
    try out.appendSlice(a, self.data.items);
    try out.appendSlice(a, "plot ");
    try out.appendSlice(a, self.clauses.items);
    try out.append(a, '\n');

    return out.toOwnedSlice(a);
}

fn run(self: *const Figure, script: []const u8, persist: bool) !void {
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

// API Cleaners

/// Show Figure
/// cleans all commands, configurations and data from the figure handle
pub fn show(self: *Figure) !void {
    const script = try self.build(.window);
    defer self.allocator.free(script);
    try self.run(script, true);
    self.clear();
}

/// Saves Figure
/// cleans all commands, configurations and data from the figure handle
/// @param: path [[]const u8]
/// Supported files: png, jpg, jpeg, gif, svg, pdf, eps
pub fn savefig(self: *Figure, path: []const u8) !void {
    const script = try self.build(.{ .file = path });
    defer self.allocator.free(script);
    try self.run(script, false);
    self.clear();
}

/// Clears Figure
/// cleans all commands, configurations and data from the figure handle
pub fn clear(self: *Figure) void {
    self.data.clearRetainingCapacity();
    self.options.clearRetainingCapacity();
    self.clauses.clearRetainingCapacity();
    self.series_count = 0;
}

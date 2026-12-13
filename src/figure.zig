const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const Utils = @import("utils.zig");

const FileTerm = @import("files.zig").FileTerm;
const file_terms = @import("files.zig").file_terms;
const fileTerm = @import("files.zig").fileTerm;


// Figure
// figure struct for instantiating the gnuplot backend
pub const Figure = @This();

// Figure Id
fig_id: usize = 0,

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

// Global Figure Options
xmin_val: ?f64 = null,
xmax_val: ?f64 = null,
ymin_val: ?f64 = null,
ymax_val: ?f64 = null,

title_str: ?[]const u8 = null,
axis_str: ?[]const u8 = null,
datafile_sep: []const u8,

xreverse_val: bool = false,
yreverse_val: bool = false,
grid_val: bool = false,

// NOTE: Dynamic Ones
xlabel_str: ?[]u8 = null,
ylabel_str: ?[]u8 = null,

// Image
rgbpalette: ?[3]u32 = null,
cbrange: ?[]u8 = null,
colorbox: bool = false,
cblabel: ?[]const u8 = null,
cbrange_buf: [128]u8 = undefined,

// Bar
ticks: ?[]const []const u8 = null,

// Plotting and Data Handles
data: std.ArrayList(u8) = .empty,
cmds: std.ArrayList(u8) = .empty,
clauses: std.ArrayList(u8) = .empty,
series_count: usize = 0,

fn is_subplot_mode(self: *const Figure) bool {
    return (self.rows != null and self.cols != null);
}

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
        .enhanced = config.enhanced_font,
        .datafile_sep = config.delimiter,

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
    self.* = undefined;
}

// Backend Handlers
pub const Output = union(enum) {
    window,
    file: []const u8,
};

pub fn buildBody(self: *const Figure) ![]u8 {
    if (self.clauses.items.len == 0 and self.cmds.items.len == 0) return error.EmptyFigure;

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
    if (self.xreverse_val) {
        try out.appendSlice(a, "set xrange [*:*] reverse\n");
    }
    if (self.yreverse_val) {
        try out.appendSlice(a, "set yrange [*:*] reverse\n");
    }
    if (self.xmin_val) |xmin| if (self.xmax_val) |xmax| {
        try out.print(a, "set xrange [{d}:{d}]\n", .{ xmin, xmax });
    };
    if (self.ymin_val) |ymin| if (self.ymax_val) |ymax| {
        try out.print(a, "set yrange [{d}:{d}]\n", .{ ymin, ymax });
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
    if (self.rgbpalette) |p| try out.print(a, "set palette rgbformulae {d},{d},{d}\n", .{p[0], p[1], p[2]});
    if (self.cbrange) |r| try out.print(a, "set cbrange {s}\n", .{r}) else try out.appendSlice(a, "set cbrange [*:*]\n");
    if (self.cblabel) |l| try out.print(a, "set cblabel '{s}'\n", .{l});
    if (self.colorbox) try out.print(a, "set colorbox\nunset key\nset size ratio -1\n", .{});


    // Commands
    try out.appendSlice(a, self.cmds.items);

    // Data
    try out.appendSlice(a, self.data.items);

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
    // try out.appendSlice(a, "plot ");
    try out.appendSlice(a, self.clauses.items);
    try out.append(a, '\n');

    return out.toOwnedSlice(a);
}

pub fn build(self: *const Figure, output: Output) ![]u8 {
    const body = try self.buildBody();
    defer self.allocator.free(body);

    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    try out.appendSlice(a, "reset\n");
    if (!std.mem.eql(u8, self.datafile_sep, " ")) try out.print(a, "set datafile separator '{s}'\n", .{self.datafile_sep});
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

pub fn dump(self: *Figure, path: []const u8) !void {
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
    self.cmds.clearRetainingCapacity();
    self.clauses.clearRetainingCapacity();
    self.series_count = 0;
}

// Commands Directly
pub fn command(self: *Figure, comptime fmt: []const u8, args: anytype) !void {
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
    color: []const u8 = "black",
};

pub fn xlabel(self: *Figure, label: []const u8, option: LabelOptions) void {
    if (self.xlabel_str) |xlab| {
        self.allocator.free(xlab);
        self.xlabel_str = null;
    }
    self.xlabel_str = self.allocator.print(
        "set xlabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", 
        .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color }
    ) catch |err| {
        std.log.err("failed to format xlabel: {}", .{err});
        return;
    };
}
pub fn ylabel(self: *Figure, label: []const u8, option: LabelOptions) void {
    if (self.ylabel_str) |ylab| {
        self.allocator.free(ylab);
        self.ylabel_str = null;
    }
    self.ylabel_str = self.allocator.print(
        "set ylabel '{s}' font '{s},{d}' offset {d},{d} textcolor rgb '{s}'\n", 
        .{ label, option.font, option.fontsize, option.offset_x, option.offset_y, option.color }
    ) catch |err| {
        std.log.err("failed to format ylabel: {}", .{err});
        return;
    };
}

// Limits

/// Set X axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn xlim(self: *Figure, min: f64, max: f64) void {
    self.xmin_val = min;
    self.xmax_val = max;
}

/// Set Y axis limits
/// @param min: minimum limit [f64]
/// @param max: maximum limit [f64]
pub fn ylim(self: *Figure, min: f64, max: f64) void {
    self.ymin_val = min;
    self.ymax_val = max;
}

// Axes Reverse

/// Reverse X axis
pub fn xreverse(self: *Figure) void {
    self.xreverse_val = true;
}

/// Reverse Y axis
pub fn yreverse(self: *Figure) void {
    self.yreverse_val = true;
}

/// Axis State
/// @param state:
///         "off": no axis
///         "off-labels": no axis labels
///         "off-ticks": no axis ticks
///         "off-border": no fig border
pub fn axis(self: *Figure, state: []const u8) void {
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
pub fn grid(self: *Figure) void {
    self.grid_val = true;
}

/// Figure Title
/// @param t: title [[]const u8]
pub fn title(self: *Figure, t: []const u8) void {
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
    // Checks
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) Utils.VectorToArray(y_) else y_;
    if (!(comptime Utils.check_type(@TypeOf(x))) | !(comptime Utils.check_type(@TypeOf(y)))) {
        return error.GnuplotMismatchDataType;
    }
    if (x.len != y.len) return error.LengthMismatch;


    // ID
    const id = self.series_count;
    const a = self.allocator;

    // Add Data to Figure Handle
    try self.data.print(a, "$d{d}_{d} << EOD\n", .{self.fig_id, id});
    for (x, y) |xi, yi| {
        try self.data.print(a, "{d}{s}{d}\n", .{ xi, self.datafile_sep, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    const style = if (option.points) "linespoints" else "lines";

    // Add Clauses for Line Plot
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d}_{d} using 1:2 with {s} lw {d} dt {d}", .{ self.fig_id, id, style, option.linewidth, option.linetype });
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
pub fn plotFile(self: *Figure, path: []const u8, x_index: usize, y_index: usize, header: bool, option: PlotOptions) !void {
    const a = self.allocator;
    const skip = if (header) "every ::1" else "";

    const style = if (option.points) "linespoints" else "lines";
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(
        a, 
        "'{s}' {s} using {d}:{d} with {s} lw {d} dt {d}", 
        .{ path, skip, x_index, y_index, style, option.linewidth, option.linetype }
    );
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

// Scatter Plot
pub const ScatterOptions = struct {
    label: ?[]const u8 = null,
    color: ?[]const u8 = null,
    pointsize: f32 = 1.0,
    pointtype: u32 = 7,
};
pub fn scatter(self: *Figure, x_: anytype, y_: anytype, option: ScatterOptions) !void {
    // Checks
    const x = if (comptime Utils.check_vector(@TypeOf(x_))) Utils.VectorToArray(x_) else x_;
    const y = if (comptime Utils.check_vector(@TypeOf(y_))) Utils.VectorToArray(y_) else y_;
    if (!(comptime Utils.check_type(@TypeOf(x))) | !(comptime Utils.check_type(@TypeOf(y)))) {
        return error.GnuplotMismatchDataType;
    }
    if (x.len != y.len) return error.LengthMismatch;

    // ID and Allocator
    const id = self.series_count;
    const a = self.allocator;

    // Data Handling
    try self.data.print(a, "$d{d}_{d} << EOD\n", .{self.fig_id, id});
    for (x, y) |xi, yi| {
        try self.data.print(a, "{d}{s}{d}\n", .{ xi, self.datafile_sep, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    // Clauses
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d}_{d} using 1:2 with points ps {d} pt {d}", .{ self.fig_id, id, option.pointsize, option.pointtype });
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }
    self.series_count += 1;
}
pub fn scatterFile(self: *Figure, path: []const u8, x_index: usize, y_index: usize, header: bool, option: ScatterOptions) !void {
    const a = self.allocator;
    const skip = if (header) "every ::1" else "";
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(
        a, 
        "'{s}' {s} using {d}:{d} with points ps {d} pt {d}", 
        .{ path, skip, x_index, y_index, option.pointsize, option.pointtype }
    );
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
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

pub fn bar(self: *Figure, data_: anytype, option: BarOptions) !void {
    // Checks
    const data = if (comptime Utils.check_vector(@TypeOf(data_))) Utils.VectorToArray(data_) else data_;
    if (comptime !Utils.check_type(@TypeOf(data))) {
        return error.GnuplotMismatchDataType;
    }

    // ID and Allocator
    const id = self.series_count;
    const a = self.allocator;

    // Data Handling
    try self.data.print(a, "$d{d} << EOD\n", .{id});
    for (1..(data.len + 1), data) |xi, yi| {
        try self.data.print(a, "{d}{s}{d}\n", .{ xi, self.datafile_sep, yi });
    }
    try self.data.appendSlice(a, "EOD\n");

    // Clauses
    if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
    if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");
    try self.clauses.print(a, "$d{d} using 1:2 with boxes", .{id});
    if (option.color) |c| try self.clauses.print(a, " lc rgb '{s}'", .{c});
    if (option.label) |l| {
        try self.clauses.print(a, " title '{s}'", .{l});
    } else {
        try self.clauses.appendSlice(a, " notitle");
    }

    // TODO:
    // Currently Straight-up passing via cmds
    // Need to figure out if its needed
    self.ticks = option.ticks;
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


// Image Showin
pub const ImageConfig = struct {
    rgbformulae: [3]u32 = [_]u32{ 33, 13, 10 },
    cblabel: ?[]const u8 = null,
    label: ?[]const u8 = null,

    cbrangex: ?f32 = null,
    cbrangey: ?f32 = null,
};

pub fn imshow(self: *Figure, image_: anytype, width: usize, height: usize, options: ImageConfig) !void {
    const image = if (comptime Utils.check_vector(@TypeOf(image_))) Utils.VectorToArray(image_) else image_;

    var ext: ?[]const u8 = null;
    if (comptime Utils.is_string(@TypeOf(image))) {
        const file = fileTerm(image) catch FileTerm{ .ext = "null", .inches = false, .term = "null" };
        ext = file.ext;
        if (std.mem.eql(u8, ext.?, "null")) {
            return error.MismatchImageFileType;
        }
        const a = self.allocator;

        if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
        if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");


        try self.clauses.print(a, "'{s}' binary filetype={s} with rgbimage", .{ image, ext.? });
        if (options.label) |t| {
            try self.clauses.print(a, " title '{s}'", .{t});
        } else {
            try self.clauses.appendSlice(a, " notitle");
        }
    } else {
        if (!(comptime Utils.check_type(@TypeOf(image)))) {
            return error.MismatchImageDataType;
        }
        const id = self.series_count;
        const a = self.allocator;

        try self.data.print(a, "$d{d}_{d} << EOD\n", .{self.fig_id, id});
        for (0..height) |y| {
            for (0..width) |x| {
                const index = width * y + x;
                const value = image[index];
                try self.data.print(a, "{d} ", .{value});
            }
            try self.data.print(a, "\n", .{});
        }
        try self.data.appendSlice(a, "EOD\n");
        if (self.clauses.items.len == 0) try self.clauses.appendSlice(a, "plot ");
        if (self.clauses.items.len > 5) try self.clauses.appendSlice(a, ", ");


        try self.clauses.print(a, "$d{d}_{d} matrix with image", .{self.fig_id, id});
        if (options.label) |t| {
            try self.clauses.print(a, " title '{s}'", .{t});
        } else {
            try self.clauses.appendSlice(a, " notitle");
        }

        self.series_count += 1;
    }
    self.rgbpalette = [3]u32{options.rgbformulae[0], options.rgbformulae[1], options.rgbformulae[2]};
    if (options.cbrangex) |cx| if (options.cbrangey) |cy| {
        self.cbrange = try std.fmt.bufPrint(&self.cbrange_buf, "[{d}:{d}]", .{cx, cy});
    };
    self.colorbox = true;

    if (options.cblabel) |l| self.cblabel = l;
}









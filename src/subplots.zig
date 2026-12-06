const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const Figure = @import("figure.zig");

const FileTerm = @import("files.zig").FileTerm;
const file_terms = @import("files.zig").file_terms;
const fileTerm = @import("files.zig").fileTerm;

const Subplot = @This();

// IO and Allocator
io: Io,
allocator: std.mem.Allocator,

width: u32,
height: u32,
term: []const u8,
gnuplot: []const u8,
font: ?[]const u8,
enhanced: bool,


subplot_title: ?[]const u8 = null,
rows: usize = 0,
cols: usize = 0,

// Dynamic Fields
subplots: std.ArrayList(Figure) = .empty,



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
pub fn init(io: Io, allocator: std.mem.Allocator, rows: usize, cols: usize, config: Options) Subplot {
    return Subplot{
        .width = config.width,
        .height = config.height,
        .term = config.term,
        .gnuplot = config.gnuplot,
        .font = config.font,
        .enhanced = config.enhanced_font,

        .io = io,
        .allocator = allocator,

        .rows = rows,
        .cols = cols,
    };
}


/// Deinitialize The Figure Handle
/// removes session related instructions
/// removes passed Subplots
/// @returns void
pub fn deinit(self: *Subplot) void {
    // Subplot Arrays
    for (self.subplots.items) |*plot| {
        plot.deinit();
    }
    self.subplots.deinit(self.allocator);
    self.* = undefined;
}

fn firstInit(self: *Subplot) !void {
    errdefer {
        for (self.subplots.items) |*plot| {
            plot.deinit();
        }
        self.subplots.deinit(self.allocator);
    }
    if (self.rows == 0 or self.cols == 0) return error.SubplotIndexError;
    const len = self.rows * self.cols;
    try self.subplots.ensureTotalCapacity(self.allocator, len);
    for (0..len) |i| {
        var fig = Figure.init(self.io, self.allocator, .{});
        fig.fig_id = i;
        self.subplots.appendAssumeCapacity(fig);
    }
}

pub fn subplot(self: *Subplot, row: usize, col: usize) !*Figure {
    if (self.subplots.items.len == 0) try self.firstInit();
    if (row >= self.rows or col >= self.cols) return error.SubplotIndexError;
    const index = row * self.cols + col;
    return &self.subplots.items[index];
}

// Backend Handlers
pub const Output = union(enum) {
    window,
    file: []const u8,
};

fn build(self: *Subplot, output: Output) ![]u8 {
    const a = self.allocator;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);

    try out.appendSlice(a, "reset\n");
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

    try out.print(a, "set multiplot layout {d},{d}", .{ self.rows, self.cols });
    if (self.subplot_title) |t| {
        try out.print(a, " title '{s}'\n", .{t});
    } else {
        try out.appendSlice(a, "\n");
    }

    for (self.subplots.items) |*plot| {
        if (plot.clauses.items.len == 0) {
            try out.appendSlice(a, "set multiplot next\n");
            continue;
        }
        const body = try plot.buildBody();
        defer a.free(body);
        try out.appendSlice(a, body);
    }

    try out.appendSlice(a, "unset multiplot\n");
    return out.toOwnedSlice(a);
}

fn run(self: *const Subplot, script: []const u8, persist: bool) !void {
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

pub fn dump(self: *Subplot, path: []const u8) !void {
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
pub fn show(self: *Subplot) !void {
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
pub fn clear(self: *Subplot) void {
    for (self.subplots.items) |*plot| {
        plot.clear();
    }
}

// Options
pub fn title(self: *Subplot, t: []const u8) void {
    self.subplot_title = t;
}

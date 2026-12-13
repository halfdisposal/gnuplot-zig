const std = @import("std");
const builtin = @import("builtin");

const root = @import("root.zig");
const Figure = @import("figure.zig").Figure;
const Subplot = @import("subplots.zig");
const Utils = @import("utils.zig");
const Files = @import("files.zig");

const testing = std.testing;

const expected_term = switch (builtin.os.tag) {
    .windows => "windows",
    .linux => "qt",
    .macos => "aqua",
    else => "qt",
};

fn testFigure(a: std.mem.Allocator) Figure {
    return Figure.init(undefined, a, .{});
}

fn figureWith(a: std.mem.Allocator, options: Figure.Options) Figure {
    return Figure.init(undefined, a, options);
}

fn expectContains(haystack: []const u8, needle: []const u8) !void {
    if (std.mem.indexOf(u8, haystack, needle) == null) {
        std.debug.print("\nmissing: {s}\nin:\n{s}\n", .{ needle, haystack });
        return error.TestUnexpectedResult;
    }
}

fn expectNotContains(haystack: []const u8, needle: []const u8) !void {
    if (std.mem.indexOf(u8, haystack, needle) != null) {
        std.debug.print("\nunexpected: {s}\nin:\n{s}\n", .{ needle, haystack });
        return error.TestUnexpectedResult;
    }
}

fn indexOfOrFail(haystack: []const u8, needle: []const u8) !usize {
    return std.mem.indexOf(u8, haystack, needle) orelse {
        std.debug.print("\nmissing: {s}\nin:\n{s}\n", .{ needle, haystack });
        return error.TestUnexpectedResult;
    };
}

fn expectBefore(haystack: []const u8, first: []const u8, second: []const u8) !void {
    const i = try indexOfOrFail(haystack, first);
    const j = try indexOfOrFail(haystack, second);
    if (i >= j) {
        std.debug.print("\n'{s}' should come before '{s}' in:\n{s}\n", .{ first, second, haystack });
        return error.TestUnexpectedResult;
    }
}

fn expectAnyError(result: anytype) !void {
    if (result) |_| return error.TestUnexpectedResult else |_| {}
}

fn addLine(fig: *Figure) !void {
    try fig.plot([_]i32{ 1, 2, 3 }, [_]i32{ 4, 5, 6 }, .{});
}

fn readBack(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(testing.io, path, a, .limited(1 << 20));
}

fn removeFile(path: []const u8) void {
    std.Io.Dir.cwd().deleteFile(testing.io, path) catch {};
}

test "is_string accepts byte slices and byte arrays" {
    try testing.expect(Utils.is_string([]const u8));
    try testing.expect(Utils.is_string([]u8));
    try testing.expect(Utils.is_string(*const [5]u8));
    try testing.expect(Utils.is_string([5]u8));
    try testing.expect(Utils.is_string(@TypeOf("literal")));
}

test "is_string rejects non byte types" {
    try testing.expect(!Utils.is_string([]const i32));
    try testing.expect(!Utils.is_string(*const [3]i32));
    try testing.expect(!Utils.is_string([3]f64));
    try testing.expect(!Utils.is_string(u8));
    try testing.expect(!Utils.is_string(*const u8));
    try testing.expect(!Utils.is_string([*]const u8));
}

test "check_type accepts numeric arrays" {
    try testing.expect(Utils.check_type([3]i32));
    try testing.expect(Utils.check_type([3]u8));
    try testing.expect(Utils.check_type([4]f32));
    try testing.expect(Utils.check_type([4]f64));
}

test "check_type accepts numeric slices" {
    try testing.expect(Utils.check_type([]const i32));
    try testing.expect(Utils.check_type([]f64));
    try testing.expect(Utils.check_type([]const f32));
}

test "check_type accepts single pointers to numeric arrays" {
    try testing.expect(Utils.check_type(*const [3]f64));
    try testing.expect(Utils.check_type(*[3]i32));
}

test "check_type rejects empty arrays" {
    try testing.expect(!Utils.check_type([0]f64));
    try testing.expect(!Utils.check_type(*const [0]i32));
}

test "check_type rejects non numeric containers and scalars" {
    try testing.expect(!Utils.check_type([3]bool));
    try testing.expect(!Utils.check_type([]const bool));
    try testing.expect(!Utils.check_type(f64));
    try testing.expect(!Utils.check_type(i32));
    try testing.expect(!Utils.check_type(*const f64));
    try testing.expect(!Utils.check_type([]const []const u8));
    try testing.expect(!Utils.check_type([2][2]i32));
    try testing.expect(!Utils.check_type([*]const f64));
}

test "check_float accepts floats and pointers to floats" {
    try testing.expect(Utils.check_float(f32));
    try testing.expect(Utils.check_float(f64));
    try testing.expect(Utils.check_float(comptime_float));
    try testing.expect(Utils.check_float(*const f64));
    try testing.expect(Utils.check_float(*const comptime_float));
}

test "check_float rejects everything else" {
    try testing.expect(!Utils.check_float(i32));
    try testing.expect(!Utils.check_float(comptime_int));
    try testing.expect(!Utils.check_float([]const f64));
    try testing.expect(!Utils.check_float([3]f64));
    try testing.expect(!Utils.check_float(*const i32));
    try testing.expect(!Utils.check_float(bool));
}

test "check_int accepts integers and pointers to integers" {
    try testing.expect(Utils.check_int(i32));
    try testing.expect(Utils.check_int(u8));
    try testing.expect(Utils.check_int(usize));
    try testing.expect(Utils.check_int(comptime_int));
    try testing.expect(Utils.check_int(*const i64));
    try testing.expect(Utils.check_int(*const comptime_int));
}

test "check_int rejects everything else" {
    try testing.expect(!Utils.check_int(f64));
    try testing.expect(!Utils.check_int(comptime_float));
    try testing.expect(!Utils.check_int([]const i32));
    try testing.expect(!Utils.check_int([3]i32));
    try testing.expect(!Utils.check_int(*const f64));
    try testing.expect(!Utils.check_int(bool));
}

test "check_vector accepts numeric vectors and pointers to them" {
    try testing.expect(Utils.check_vector(@Vector(4, f64)));
    try testing.expect(Utils.check_vector(@Vector(4, f32)));
    try testing.expect(Utils.check_vector(@Vector(8, i32)));
    try testing.expect(Utils.check_vector(*const @Vector(4, f64)));
    try testing.expect(Utils.check_vector(*@Vector(2, u16)));
}

test "check_vector rejects non vectors and non numeric vectors" {
    try testing.expect(!Utils.check_vector(@Vector(4, bool)));
    try testing.expect(!Utils.check_vector([4]f64));
    try testing.expect(!Utils.check_vector([]const f64));
    try testing.expect(!Utils.check_vector(f64));
    try testing.expect(!Utils.check_vector(*const [4]f64));
    try testing.expect(!Utils.check_vector(*const @Vector(4, bool)));
}

test "VectorToArray converts a vector by value" {
    const v: @Vector(3, f64) = .{ 1.5, 2.5, 3.5 };
    const arr = Utils.VectorToArray(v);
    try testing.expect(@TypeOf(arr) == [3]f64);
    try testing.expectEqualSlices(f64, &.{ 1.5, 2.5, 3.5 }, &arr);
}

test "VectorToArray converts a pointer to a vector" {
    const v: @Vector(3, i32) = .{ 1, 2, 3 };
    const arr = Utils.VectorToArray(&v);
    try testing.expect(@TypeOf(arr) == [3]i32);
    try testing.expectEqualSlices(i32, &.{ 1, 2, 3 }, &arr);
}

test "linspace with integer bounds omits the endpoint" {
    const arr = Utils.linspace(0, 10, 5);
    try testing.expect(@TypeOf(arr) == [5]f64);
    try testing.expectEqualSlices(f64, &.{ 0, 2, 4, 6, 8 }, &arr);
}

test "linspace with float bounds" {
    const arr = Utils.linspace(1.5, 3.5, 4);
    try testing.expectEqualSlices(f64, &.{ 1.5, 2.0, 2.5, 3.0 }, &arr);
}

test "linspace with runtime typed floats" {
    var start: f64 = 0.0;
    var stop: f64 = 1.0;
    start += 0.0;
    stop += 0.0;
    const arr = Utils.linspace(start, stop, 4);
    try testing.expectEqualSlices(f64, &.{ 0.0, 0.25, 0.5, 0.75 }, &arr);
}

test "linspace with negative start" {
    const arr = Utils.linspace(-4, 4, 4);
    try testing.expectEqualSlices(f64, &.{ -4, -2, 0, 2 }, &arr);
}

test "linspace with equal bounds is constant" {
    const arr = Utils.linspace(3, 3, 3);
    try testing.expectEqualSlices(f64, &.{ 3, 3, 3 }, &arr);
}

test "linspace with a single point returns the start" {
    const arr = Utils.linspace(7, 9, 1);
    try testing.expectEqualSlices(f64, &.{7}, &arr);
}

test "vspace returns a vector of f64 with the same values as linspace" {
    const v = Utils.vspace(0, 8, 4);
    try testing.expect(@TypeOf(v) == @Vector(4, f64));
    const arr = Utils.VectorToArray(v);
    const lin = Utils.linspace(0, 8, 4);
    try testing.expectEqualSlices(f64, &lin, &arr);
    try testing.expectEqualSlices(f64, &.{ 0, 2, 4, 6 }, &arr);
}

test "vspace with float bounds" {
    const arr = Utils.VectorToArray(Utils.vspace(0.5, 2.5, 4));
    try testing.expectEqualSlices(f64, &.{ 0.5, 1.0, 1.5, 2.0 }, &arr);
}

test "root re-exports the public api" {
    try testing.expect(root.Figure == Figure);
    try testing.expect(root.Subplot == Subplot);
    try testing.expect(root.Utils == Utils);
    const a = root.linspace(0, 6, 3);
    try testing.expectEqualSlices(f64, &.{ 0, 2, 4 }, &a);
    const v = root.vspace(0, 6, 3);
    try testing.expect(@TypeOf(v) == @Vector(3, f64));
}

test "file_terms lists every supported extension" {
    try testing.expectEqual(@as(usize, 7), Files.file_terms.len);
}

test "fileTerm maps extensions to gnuplot terminals" {
    const cases = [_]struct {
        path: []const u8,
        ext: []const u8,
        term: []const u8,
        inches: bool,
    }{
        .{ .path = "a.png", .ext = "png", .term = "pngcairo", .inches = false },
        .{ .path = "a.jpg", .ext = "jpg", .term = "jpeg", .inches = false },
        .{ .path = "a.jpeg", .ext = "jpeg", .term = "jpeg", .inches = false },
        .{ .path = "a.gif", .ext = "gif", .term = "gif", .inches = false },
        .{ .path = "a.svg", .ext = "svg", .term = "svg", .inches = false },
        .{ .path = "a.pdf", .ext = "pdf", .term = "pdfcairo", .inches = true },
        .{ .path = "a.eps", .ext = "eps", .term = "epscairo", .inches = true },
    };
    for (cases) |c| {
        const t = try Files.fileTerm(c.path);
        try testing.expectEqualStrings(c.ext, t.ext);
        try testing.expectEqualStrings(c.term, t.term);
        try testing.expectEqual(c.inches, t.inches);
    }
}

test "fileTerm ignores extension case" {
    const t = try Files.fileTerm("PLOT.PnG");
    try testing.expectEqualStrings("png", t.ext);
    const u = try Files.fileTerm("figure.PDF");
    try testing.expectEqualStrings("pdfcairo", u.term);
}

test "fileTerm uses only the last extension of a nested path" {
    const t = try Files.fileTerm("out/figs/my.plot.v2.gif");
    try testing.expectEqualStrings("gif", t.ext);
}

test "fileTerm rejects unsupported or missing extensions" {
    try testing.expectError(error.UnsupportedFormat, Files.fileTerm("plot.bmp"));
    try testing.expectError(error.UnsupportedFormat, Files.fileTerm("plot"));
    try testing.expectError(error.UnsupportedFormat, Files.fileTerm("plot."));
    try testing.expectError(error.UnsupportedFormat, Files.fileTerm(""));
    try testing.expectError(error.UnsupportedFormat, Files.fileTerm("archive.tar.gz"));
}

test "Figure.init applies default options" {
    var fig = testFigure(testing.allocator);
    defer fig.deinit();
    try testing.expectEqual(@as(u32, 1024), fig.width);
    try testing.expectEqual(@as(u32, 750), fig.height);
    try testing.expectEqualStrings(expected_term, fig.term);
    try testing.expectEqualStrings("gnuplot", fig.gnuplot);
    try testing.expectEqualStrings(" ", fig.datafile_sep);
    try testing.expect(fig.font == null);
    try testing.expect(fig.enhanced);
    try testing.expectEqual(@as(usize, 0), fig.fig_id);
    try testing.expectEqual(@as(usize, 0), fig.series_count);
    try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
    try testing.expectEqual(@as(usize, 0), fig.data.items.len);
    try testing.expectEqual(@as(usize, 0), fig.cmds.items.len);
}

test "Figure.init stores custom options" {
    var fig = figureWith(testing.allocator, .{
        .width = 640,
        .height = 480,
        .term = "wxt",
        .gnuplot = "/usr/bin/gnuplot",
        .font = "Mono,10",
        .enhanced_font = false,
        .delimiter = ",",
    });
    defer fig.deinit();
    try testing.expectEqual(@as(u32, 640), fig.width);
    try testing.expectEqual(@as(u32, 480), fig.height);
    try testing.expectEqualStrings("wxt", fig.term);
    try testing.expectEqualStrings("/usr/bin/gnuplot", fig.gnuplot);
    try testing.expectEqualStrings("Mono,10", fig.font.?);
    try testing.expect(!fig.enhanced);
    try testing.expectEqualStrings(",", fig.datafile_sep);
}

test "empty figure cannot be built" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try testing.expectError(error.EmptyFigure, fig.buildBody());
    try testing.expectError(error.EmptyFigure, fig.build(.window));
    try testing.expectError(error.EmptyFigure, fig.build(.{ .file = "out.png" }));
}

test "plot with default options produces the exact body" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqualStrings(
        "set cbrange [*:*]\n$d0_0 << EOD\n1 4\n2 5\n3 6\nEOD\nplot $d0_0 using 1:2 with lines lw 1 dt 1 notitle\n",
        body,
    );
    try testing.expectEqual(@as(usize, 1), fig.series_count);
}

test "plot formats float data" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]f64{ 0.5, 1.5 }, [_]f64{ 2.5, 3.5 }, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0.5 2.5\n1.5 3.5\nEOD\n");
}

test "plot accepts pointers to arrays and slices" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const x = [_]f64{ 1.5, 2.5 };
    const y = [_]f64{ 3.5, 4.5 };
    const xs: []const i32 = &.{ 1, 2, 3 };
    const ys: []const i32 = &.{ 7, 8, 9 };
    try fig.plot(&x, &y, .{});
    try fig.plot(xs, ys, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n1.5 3.5\n2.5 4.5\nEOD\n");
    try expectContains(body, "$d0_1 << EOD\n1 7\n2 8\n3 9\nEOD\n");
    try testing.expectEqual(@as(usize, 2), fig.series_count);
}

test "plot accepts simd vectors" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot(Utils.vspace(0, 4, 4), Utils.vspace(0, 8, 4), .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0 0\n1 2\n2 4\n3 6\nEOD\n");
}

test "plot accepts pointers to simd vectors" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const x = Utils.vspace(0, 4, 4);
    const y = Utils.vspace(0, 8, 4);
    try fig.plot(&x, &y, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0 0\n1 2\n2 4\n3 6\nEOD\n");
}

test "plot rejects mismatched lengths without touching the figure" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const xs: []const f64 = &.{ 1, 2, 3 };
    const ys: []const f64 = &.{ 1, 2 };
    try testing.expectError(error.LengthMismatch, fig.plot(xs, ys, .{}));
    try testing.expectEqual(@as(usize, 0), fig.data.items.len);
    try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
    try testing.expectEqual(@as(usize, 0), fig.series_count);
}

test "plot rejects invalid data types" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const empty = [_]f64{};
    try testing.expectError(error.GnuplotMismatchDataType, fig.plot(empty, empty, .{}));
    try testing.expectEqual(@as(usize, 0), fig.series_count);
}

test "plot label and color" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{ .label = "sin", .color = "#ff0000" });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "with lines lw 1 dt 1 lc rgb '#ff0000' title 'sin'\n");
    try expectNotContains(body, "notitle");
}

test "plot line width and line type" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{ .linewidth = 2.5, .linetype = 3 });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "with lines lw 2.5 dt 3 notitle");
}

test "plot with points uses linespoints" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{ .points = true });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "with linespoints lw 1 dt 1 pt 7 ps 1.5 pointinterval 2 notitle");
    try expectNotContains(body, "pointnumber");
}

test "plot emits every option in order" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{
        .label = "curve",
        .color = "#ff0000",
        .linewidth = 2.5,
        .linetype = 3,
        .points = true,
        .pointsize = 2.5,
        .pointstyle = 5,
        .pointinterval = 3.0,
        .pointnumber = 10.0,
    });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(
        body,
        "plot $d0_0 using 1:2 with linespoints lw 2.5 dt 3 lc rgb '#ff0000' pt 5 ps 2.5 pointinterval 3 pointnumber 10 title 'curve'\n",
    );
}

test "multiple series share a single plot command" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{});
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 5, 6 }, .{ .label = "b" });
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 7, 8 }, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqual(@as(usize, 3), fig.series_count);
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, body, "plot "));
    try expectContains(body, "$d0_0 using 1:2 with lines lw 1 dt 1 notitle, $d0_1 using 1:2 with lines lw 1 dt 1 title 'b', $d0_2 using 1:2");
    try expectBefore(body, "$d0_0 << EOD", "$d0_1 << EOD");
    try expectBefore(body, "$d0_1 << EOD", "$d0_2 << EOD");
    try expectBefore(body, "EOD\nplot ", "$d0_0 using");
}

test "fig_id prefixes dataset names" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.fig_id = 3;
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d3_0 << EOD\n");
    try expectContains(body, "plot $d3_0 using 1:2");
    try expectNotContains(body, "$d0_0");
}

test "custom delimiter is used in data and build header" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .term = "wxt", .delimiter = "," });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.window);
    defer a.free(script);
    try expectContains(script, "$d0_0 << EOD\n1,4\n2,5\n3,6\nEOD\n");
    try expectContains(script, "set datafile separator ','\n");
    try expectBefore(script, "reset\n", "set datafile separator ','\n");
    try expectBefore(script, "set datafile separator ','\n", "set terminal wxt");
}

test "default delimiter emits no separator command" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .term = "wxt" });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.window);
    defer a.free(script);
    try expectNotContains(script, "datafile separator");
}

test "plotFile without header" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plotFile("data.csv", 1, 2, false, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "plot 'data.csv' ");
    try expectContains(body, "using 1:2 with lines lw 1 dt 1 notitle\n");
    try expectNotContains(body, "every");
    try expectNotContains(body, "<< EOD");
    try testing.expectEqual(@as(usize, 1), fig.series_count);
}

test "plotFile with header skips the first row" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plotFile("data.csv", 2, 3, true, .{ .label = "col", .color = "blue", .points = true });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(
        body,
        "plot 'data.csv' every ::1 using 2:3 with linespoints lw 1 dt 1 lc rgb 'blue' pt 7 ps 1.5 pointinterval 2 title 'col'\n",
    );
}

test "scatter with default options produces the exact clause" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.scatter([_]i32{ 1, 2, 3 }, [_]i32{ 4, 5, 6 }, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqualStrings(
        "set cbrange [*:*]\n$d0_0 << EOD\n1 4\n2 5\n3 6\nEOD\nplot $d0_0 using 1:2 with points ps 1 pt 7 notitle\n",
        body,
    );
}

test "scatter options" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.scatter([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{
        .label = "pts",
        .color = "blue",
        .pointsize = 2.5,
        .pointtype = 5,
    });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "plot $d0_0 using 1:2 with points ps 2.5 pt 5 lc rgb 'blue' title 'pts'\n");
}

test "scatter accepts simd vectors" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.scatter(Utils.vspace(0, 4, 4), Utils.vspace(0, 8, 4), .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0 0\n1 2\n2 4\n3 6\nEOD\n");
}

test "scatter validates its input" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const xs: []const f64 = &.{ 1, 2, 3 };
    const ys: []const f64 = &.{ 1, 2 };
    try testing.expectError(error.LengthMismatch, fig.scatter(xs, ys, .{}));
    const empty = [_]i32{};
    try testing.expectError(error.GnuplotMismatchDataType, fig.scatter(empty, empty, .{}));
    try testing.expectEqual(@as(usize, 0), fig.series_count);
    try testing.expectEqual(@as(usize, 0), fig.data.items.len);
}

test "scatterFile with and without header" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.scatterFile("pts.dat", 3, 4, true, .{ .label = "p", .color = "red", .pointsize = 2.5, .pointtype = 9 });
    try fig.scatterFile("more.dat", 1, 2, false, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "plot 'pts.dat' every ::1 using 3:4 with points ps 2.5 pt 9 lc rgb 'red' title 'p', 'more.dat' ");
    try expectContains(body, "using 1:2 with points ps 1 pt 7 notitle\n");
    try testing.expectEqual(@as(usize, 2), fig.series_count);
}

test "plot scatter and file series can be combined" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.plot([_]i32{ 1, 2 }, [_]i32{ 3, 4 }, .{});
    try fig.scatter([_]i32{ 1, 2 }, [_]i32{ 5, 6 }, .{});
    try fig.plotFile("f.dat", 2, 3, false, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqual(@as(usize, 3), fig.series_count);
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, body, "plot "));
    try expectBefore(body, "$d0_0 using 1:2 with lines", "$d0_1 using 1:2 with points");
    try expectBefore(body, "$d0_1 using 1:2 with points", "'f.dat'");
}

test "bar with default options produces the exact body" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.bar([_]i32{ 3, 1, 2 }, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqualStrings(
        "set cbrange [*:*]\n" ++
            "set style data boxes\nset boxwidth 0.5\nset style fill solid 0.5 \n" ++
            "$d0 << EOD\n1 3\n2 1\n3 2\nEOD\n" ++
            "plot $d0 using 1:2 with boxes notitle\n",
        body,
    );
}

test "bar options" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.bar([_]f64{ 1.5, 2.5 }, .{
        .boxwidth = 0.25,
        .alpha = 0.75,
        .border = true,
        .color = "green",
        .label = "bars",
    });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set boxwidth 0.25\n");
    try expectContains(body, "set style fill solid 0.75 border\n");
    try expectContains(body, "$d0 << EOD\n1 1.5\n2 2.5\nEOD\n");
    try expectContains(body, "plot $d0 using 1:2 with boxes lc rgb 'green' title 'bars'\n");
}

test "bar ticks are emitted between data and plot command" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.bar([_]i32{ 3, 1, 2 }, .{ .ticks = &.{ "a", "b", "c" } });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set xtics('a' 1,'b' 2,'c' 3)\n");
    try expectBefore(body, "EOD\n", "set xtics(");
    try expectBefore(body, "set xtics(", "plot $d0");
}

test "bar without ticks emits no xtics command" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.bar([_]i32{ 3, 1, 2 }, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectNotContains(body, "set xtics");
}

test "bar accepts simd vectors" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.bar(Utils.vspace(0, 6, 3), .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0 << EOD\n1 0\n2 2\n3 4\nEOD\n");
}

test "imshow with an integer matrix produces the exact body" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow([_]i32{ 0, 1, 2, 3 }, 2, 2, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try testing.expectEqualStrings(
        "set palette rgbformulae 33,13,10\n" ++
            "set cbrange [*:*]\n" ++
            "set colorbox\nunset key\nset size ratio -1\n" ++
            "$d0_0 << EOD\n0 1 \n2 3 \nEOD\n" ++
            "plot $d0_0 matrix with image notitle\n",
        body,
    );
    try testing.expectEqual(@as(usize, 1), fig.series_count);
}

test "imshow with a float matrix and non square shape" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow([_]f64{ 0.5, 1.5, 2.5, 3.5, 4.5, 5.5 }, 3, 2, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0.5 1.5 2.5 \n3.5 4.5 5.5 \nEOD\n");
}

test "imshow label and custom palette" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow([_]i32{ 0, 1, 2, 3 }, 2, 2, .{ .rgbformulae = .{ 7, 5, 15 }, .label = "img" });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set palette rgbformulae 7,5,15\n");
    try expectContains(body, "plot $d0_0 matrix with image title 'img'\n");
}

test "imshow color bar range needs both limits" {
    const a = testing.allocator;
    var both = testFigure(a);
    defer both.deinit();
    try both.imshow([_]i32{ 0, 1, 2, 3 }, 2, 2, .{ .cbrangex = 0.5, .cbrangey = 2.5 });
    const body_both = try both.buildBody();
    defer a.free(body_both);
    try expectContains(body_both, "set cbrange [0.5:2.5]\n");
    try expectNotContains(body_both, "set cbrange [*:*]");

    var single = testFigure(a);
    defer single.deinit();
    try single.imshow([_]i32{ 0, 1, 2, 3 }, 2, 2, .{ .cbrangex = 0.5 });
    const body_single = try single.buildBody();
    defer a.free(body_single);
    try expectContains(body_single, "set cbrange [*:*]\n");
}

test "imshow color bar label" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow([_]i32{ 0, 1, 2, 3 }, 2, 2, .{ .cblabel = "Intensity" });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set cblabel 'Intensity'\n");
    try expectBefore(body, "set cbrange", "set cblabel");
    try expectBefore(body, "set cblabel", "set colorbox");
}

test "imshow accepts simd vectors" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow(Utils.vspace(0, 4, 4), 2, 2, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n0 1 \n2 3 \nEOD\n");
}

test "imshow rejects invalid matrix types" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    const empty = [_]i32{};
    try testing.expectError(error.MismatchImageDataType, fig.imshow(empty, 0, 0, .{}));
    try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
}

test "imshow from an image file" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow("photo.png", 0, 0, .{ .label = "photo" });
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "plot 'photo.png' binary filetype=png with rgbimage title 'photo'\n");
    try expectContains(body, "set colorbox\n");
    try expectNotContains(body, "<< EOD");
}

test "imshow from an image file without a label" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.imshow("photo.jpg", 0, 0, .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "plot 'photo.jpg' binary filetype=jpg with rgbimage notitle\n");
}

test "imshow rejects unsupported image files" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try testing.expectError(error.MismatchImageFileType, fig.imshow("photo.bmp", 0, 0, .{}));
    try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
}

test "command is passed through before data" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.command("set key {s}\n", .{"top left"});
    try fig.command("set samples {d}\n", .{500});
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set key top left\nset samples 500\n");
    try expectBefore(body, "set samples 500", "$d0_0 << EOD");
}

test "figure with only commands is not empty" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try fig.command("set key off\n", .{});
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set key off\n");
    try testing.expect(std.mem.endsWith(u8, body, "\n"));
}

test "xlabel with default options" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xlabel("Time", .{});
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set xlabel 'Time' font 'Sans,14' offset 0,0 textcolor rgb 'black'\n");
}

test "ylabel with custom options" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.ylabel("Amp", .{ .font = "Mono", .fontsize = 10, .offset_x = 2, .offset_y = -3, .color = "red" });
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set ylabel 'Amp' font 'Mono,10' offset 2,-3 textcolor rgb 'red'\n");
}

test "setting a label twice replaces the previous one without leaking" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xlabel("first", .{});
    fig.xlabel("second", .{});
    fig.ylabel("alpha", .{});
    fig.ylabel("beta", .{});
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set xlabel 'second'");
    try expectNotContains(body, "'first'");
    try expectContains(body, "set ylabel 'beta'");
    try expectNotContains(body, "'alpha'");
}

test "xlim and ylim" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xlim(0, 10);
    fig.ylim(-1.5, 2.5);
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set xrange [0:10]\n");
    try expectContains(body, "set yrange [-1.5:2.5]\n");
}

test "limits are only emitted when both bounds are set" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xmin_val = 0;
    fig.ymax_val = 1;
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectNotContains(body, "set xrange");
    try expectNotContains(body, "set yrange");
}

test "axis reversal" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xreverse();
    fig.yreverse();
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set xrange [*:*] reverse\n");
    try expectContains(body, "set yrange [*:*] reverse\n");
}

test "axis states" {
    const a = testing.allocator;
    const cases = [_]struct { state: []const u8, expected: []const u8 }{
        .{ .state = "off", .expected = "unset xtics\nunset ytics\nunset xlabel\nunset ylabel\nunset border\nunset xzeroaxis\nunset yzeroaxis\n" },
        .{ .state = "off-labels", .expected = "unset xlabel\nunset ylabel\n" },
        .{ .state = "off-ticks", .expected = "unset xtics\nunset ytics\n" },
        .{ .state = "off-border", .expected = "unset border\n" },
    };
    for (cases) |c| {
        var fig = testFigure(a);
        defer fig.deinit();
        fig.axis(c.state);
        try addLine(&fig);
        const body = try fig.buildBody();
        defer a.free(body);
        try expectContains(body, c.expected);
    }
}

test "unknown axis state is ignored" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.axis("bogus");
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectNotContains(body, "unset");
}

test "later axis call replaces the earlier one" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.axis("off-border");
    fig.axis("off-ticks");
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "unset xtics\nunset ytics\n");
    try expectNotContains(body, "unset border");
}

test "grid is off by default and on after grid()" {
    const a = testing.allocator;
    var plain = testFigure(a);
    defer plain.deinit();
    try addLine(&plain);
    const plain_body = try plain.buildBody();
    defer a.free(plain_body);
    try expectNotContains(plain_body, "set grid");

    var gridded = testFigure(a);
    defer gridded.deinit();
    gridded.grid();
    try addLine(&gridded);
    const grid_body = try gridded.buildBody();
    defer a.free(grid_body);
    try expectContains(grid_body, "set grid\n");
}

test "title without and with font" {
    const a = testing.allocator;
    var plain = testFigure(a);
    defer plain.deinit();
    plain.title("My Plot");
    try addLine(&plain);
    const plain_body = try plain.buildBody();
    defer a.free(plain_body);
    try expectContains(plain_body, "set title 'My Plot'\n");
    try expectNotContains(plain_body, "font");

    var fonted = figureWith(a, .{ .font = "Arial,18" });
    defer fonted.deinit();
    fonted.title("My Plot");
    try addLine(&fonted);
    const fonted_body = try fonted.buildBody();
    defer a.free(fonted_body);
    try expectContains(fonted_body, "set title 'My Plot' font 'Arial,18'\n");
}

test "options are emitted before commands data and plot" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.xlabel("x", .{});
    fig.ylabel("y", .{});
    fig.xreverse();
    fig.yreverse();
    fig.xlim(0, 10);
    fig.ylim(-1, 1);
    fig.axis("off-ticks");
    fig.grid();
    fig.title("t");
    try fig.command("set key off\n", .{});
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    const order = [_][]const u8{
        "set xlabel",
        "set ylabel",
        "set xrange [*:*] reverse",
        "set yrange [*:*] reverse",
        "set xrange [0:10]",
        "set yrange [-1:1]",
        "unset xtics",
        "set grid",
        "set title",
        "set cbrange",
        "set key off",
        "$d0_0 << EOD",
        "plot $d0_0",
    };
    var last: usize = 0;
    for (order) |needle| {
        const idx = try indexOfOrFail(body, needle);
        try testing.expect(idx >= last);
        last = idx;
    }
}

test "build for a window uses the configured terminal" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .term = "wxt", .width = 800, .height = 600 });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.window);
    defer a.free(script);
    try testing.expect(std.mem.startsWith(u8, script, "reset\nset terminal wxt size 800, 600 enhanced\n"));
    try expectBefore(script, "set terminal", "$d0_0 << EOD");
    try expectNotContains(script, "set output");
}

test "build for a window without enhanced text" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .term = "wxt", .width = 800, .height = 600, .enhanced_font = false });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.window);
    defer a.free(script);
    try testing.expect(std.mem.startsWith(u8, script, "reset\nset terminal wxt size 800, 600\n"));
}

test "build for a window uses the platform default terminal" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.window);
    defer a.free(script);
    const expected = try std.fmt.allocPrint(a, "reset\nset terminal {s} size 1024, 750 enhanced\n", .{expected_term});
    defer a.free(expected);
    try testing.expect(std.mem.startsWith(u8, script, expected));
}

test "build for pixel based file formats" {
    const a = testing.allocator;
    const cases = [_]struct { path: []const u8, term: []const u8 }{
        .{ .path = "out.png", .term = "pngcairo" },
        .{ .path = "out.jpg", .term = "jpeg" },
        .{ .path = "out.jpeg", .term = "jpeg" },
        .{ .path = "out.gif", .term = "gif" },
        .{ .path = "out.svg", .term = "svg" },
    };
    for (cases) |c| {
        var fig = figureWith(a, .{ .width = 800, .height = 600 });
        defer fig.deinit();
        try addLine(&fig);
        const script = try fig.build(.{ .file = c.path });
        defer a.free(script);
        const header = try std.fmt.allocPrint(a, "reset\nset terminal {s} size 800, 600\nset output '{s}'\n", .{ c.term, c.path });
        defer a.free(header);
        try testing.expect(std.mem.startsWith(u8, script, header));
    }
}

test "build for inch based file formats converts pixels at 100 dpi" {
    const a = testing.allocator;
    const cases = [_]struct { path: []const u8, term: []const u8 }{
        .{ .path = "out.pdf", .term = "pdfcairo" },
        .{ .path = "out.eps", .term = "epscairo" },
    };
    for (cases) |c| {
        var fig = figureWith(a, .{ .width = 800, .height = 600 });
        defer fig.deinit();
        try addLine(&fig);
        const script = try fig.build(.{ .file = c.path });
        defer a.free(script);
        const header = try std.fmt.allocPrint(a, "reset\nset terminal {s} size 8, 6\nset output '{s}'\n", .{ c.term, c.path });
        defer a.free(header);
        try testing.expect(std.mem.startsWith(u8, script, header));
    }
}

test "build for inch based formats keeps fractional sizes" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.{ .file = "out.pdf" });
    defer a.free(script);
    try expectContains(script, "set terminal pdfcairo size 10.24, 7.5\n");
}

test "build for a file with a font" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .width = 800, .height = 600, .font = "Sans,12" });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.{ .file = "out.png" });
    defer a.free(script);
    try expectContains(script, "set terminal pngcairo size 800, 600 enhanced font 'Sans,12'\nset output 'out.png'\n");
}

test "build for a file ignores extension case" {
    const a = testing.allocator;
    var fig = figureWith(a, .{ .width = 800, .height = 600 });
    defer fig.deinit();
    try addLine(&fig);
    const script = try fig.build(.{ .file = "OUT.PNG" });
    defer a.free(script);
    try expectContains(script, "set terminal pngcairo");
    try expectContains(script, "set output 'OUT.PNG'\n");
}

test "build for an unsupported file extension fails" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    try testing.expectError(error.UnsupportedFormat, fig.build(.{ .file = "out.bmp" }));
    try testing.expectError(error.UnsupportedFormat, fig.build(.{ .file = "noextension" }));
}

test "savefig with an unsupported extension fails and keeps the figure" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    try testing.expectError(error.UnsupportedFormat, fig.savefig("out.bmp"));
    try testing.expect(fig.clauses.items.len > 0);
    try testing.expectEqual(@as(usize, 1), fig.series_count);
}

test "show keeps the figure when gnuplot cannot be started" {
    const a = testing.allocator;
    var fig = Figure.init(testing.io, a, .{ .gnuplot = "gnuplot-binary-that-does-not-exist" });
    defer fig.deinit();
    try addLine(&fig);
    try expectAnyError(fig.show());
    try testing.expect(fig.clauses.items.len > 0);
    try testing.expectEqual(@as(usize, 1), fig.series_count);
}

test "savefig keeps the figure when gnuplot cannot be started" {
    const a = testing.allocator;
    var fig = Figure.init(testing.io, a, .{ .gnuplot = "gnuplot-binary-that-does-not-exist" });
    defer fig.deinit();
    try addLine(&fig);
    try expectAnyError(fig.savefig("out.png"));
    try testing.expect(fig.clauses.items.len > 0);
}

test "clear removes data commands and clauses but keeps options" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    fig.title("kept");
    fig.grid();
    try fig.command("set key off\n", .{});
    try addLine(&fig);
    try testing.expectEqual(@as(usize, 1), fig.series_count);
    fig.clear();
    try testing.expectEqual(@as(usize, 0), fig.data.items.len);
    try testing.expectEqual(@as(usize, 0), fig.cmds.items.len);
    try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
    try testing.expectEqual(@as(usize, 0), fig.series_count);
    try testing.expectError(error.EmptyFigure, fig.buildBody());
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "set title 'kept'\n");
    try expectContains(body, "set grid\n");
    try expectContains(body, "$d0_0 << EOD\n");
    try expectNotContains(body, "set key off");
}

test "series ids restart after clear" {
    const a = testing.allocator;
    var fig = testFigure(a);
    defer fig.deinit();
    try addLine(&fig);
    try addLine(&fig);
    fig.clear();
    try addLine(&fig);
    const body = try fig.buildBody();
    defer a.free(body);
    try expectContains(body, "$d0_0 << EOD\n");
    try expectNotContains(body, "$d0_1");
}

test "Figure.dump writes the window script to disk" {
    const a = testing.allocator;
    var fig = Figure.init(testing.io, a, .{ .term = "wxt", .width = 800, .height = 600 });
    defer fig.deinit();
    try addLine(&fig);
    const path = "zig_gnuplot_figure_dump_test.gp";
    defer removeFile(path);
    try fig.dump(path);
    const written = try readBack(a, path);
    defer a.free(written);
    const expected = try fig.build(.window);
    defer a.free(expected);
    try testing.expectEqualStrings(expected, written);
}

test "Subplot.init stores grid shape and options" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 3, .{
        .width = 640,
        .height = 480,
        .term = "wxt",
        .font = "Mono,10",
        .enhanced_font = false,
    });
    defer sp.deinit();
    try testing.expectEqual(@as(usize, 2), sp.rows);
    try testing.expectEqual(@as(usize, 3), sp.cols);
    try testing.expectEqual(@as(u32, 640), sp.width);
    try testing.expectEqual(@as(u32, 480), sp.height);
    try testing.expectEqualStrings("wxt", sp.term);
    try testing.expectEqualStrings("gnuplot", sp.gnuplot);
    try testing.expectEqualStrings("Mono,10", sp.font.?);
    try testing.expect(!sp.enhanced);
    try testing.expect(sp.subplot_title == null);
    try testing.expectEqual(@as(usize, 0), sp.subplots.items.len);
}

test "Subplot.Options defaults" {
    var sp = Subplot.init(undefined, testing.allocator, 1, 1, .{});
    defer sp.deinit();
    try testing.expectEqual(@as(u32, 1024), sp.width);
    try testing.expectEqual(@as(u32, 750), sp.height);
    try testing.expectEqualStrings(expected_term, sp.term);
    try testing.expect(sp.font == null);
    try testing.expect(sp.enhanced);
}

test "Subplot.subplot lazily creates the whole grid" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 3, .{});
    defer sp.deinit();
    _ = try sp.subplot(0, 0);
    try testing.expectEqual(@as(usize, 6), sp.subplots.items.len);
}

test "Subplot.subplot assigns row major figure ids" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 3, .{});
    defer sp.deinit();
    const first = try sp.subplot(0, 0);
    const second = try sp.subplot(0, 1);
    const last = try sp.subplot(1, 2);
    try testing.expectEqual(@as(usize, 0), first.fig_id);
    try testing.expectEqual(@as(usize, 1), second.fig_id);
    try testing.expectEqual(@as(usize, 5), last.fig_id);
}

test "Subplot.subplot returns stable distinct handles" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 2, .{});
    defer sp.deinit();
    const a = try sp.subplot(1, 1);
    const b = try sp.subplot(1, 1);
    const c = try sp.subplot(0, 1);
    try testing.expect(a == b);
    try testing.expect(a != c);
}

test "Subplot.subplot rejects out of range indices" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 2, .{});
    defer sp.deinit();
    try testing.expectError(error.SubplotIndexError, sp.subplot(2, 0));
    try testing.expectError(error.SubplotIndexError, sp.subplot(0, 2));
    try testing.expectError(error.SubplotIndexError, sp.subplot(5, 5));
    _ = try sp.subplot(1, 1);
}

test "Subplot.subplot rejects an empty grid" {
    var sp = Subplot.init(undefined, testing.allocator, 0, 2, .{});
    try testing.expectError(error.SubplotIndexError, sp.subplot(0, 0));
    var sp2 = Subplot.init(undefined, testing.allocator, 2, 0, .{});
    try testing.expectError(error.SubplotIndexError, sp2.subplot(0, 0));
}

test "Subplot figures are independent and freed on deinit" {
    var sp = Subplot.init(undefined, testing.allocator, 1, 2, .{});
    defer sp.deinit();
    const left = try sp.subplot(0, 0);
    const right = try sp.subplot(0, 1);
    try addLine(left);
    try testing.expectEqual(@as(usize, 1), left.series_count);
    try testing.expectEqual(@as(usize, 0), right.series_count);
    try testing.expect(left.clauses.items.len > 0);
    try testing.expectEqual(@as(usize, 0), right.clauses.items.len);
}

test "Subplot figures keep their own labels without leaking" {
    var sp = Subplot.init(undefined, testing.allocator, 1, 2, .{});
    defer sp.deinit();
    const left = try sp.subplot(0, 0);
    const right = try sp.subplot(0, 1);
    left.xlabel("left", .{});
    right.xlabel("right", .{});
    try addLine(left);
    try addLine(right);
    const left_body = try left.buildBody();
    defer testing.allocator.free(left_body);
    const right_body = try right.buildBody();
    defer testing.allocator.free(right_body);
    try expectContains(left_body, "set xlabel 'left'");
    try expectContains(right_body, "set xlabel 'right'");
}

test "Subplot.title" {
    var sp = Subplot.init(undefined, testing.allocator, 1, 1, .{});
    defer sp.deinit();
    sp.title("Overview");
    try testing.expectEqualStrings("Overview", sp.subplot_title.?);
}

test "Subplot.clear clears every figure" {
    var sp = Subplot.init(undefined, testing.allocator, 2, 2, .{});
    defer sp.deinit();
    const a = try sp.subplot(0, 0);
    const d = try sp.subplot(1, 1);
    try addLine(a);
    try addLine(d);
    sp.clear();
    for (sp.subplots.items) |*fig| {
        try testing.expectEqual(@as(usize, 0), fig.series_count);
        try testing.expectEqual(@as(usize, 0), fig.data.items.len);
        try testing.expectEqual(@as(usize, 0), fig.clauses.items.len);
    }
}

test "Subplot.dump writes a multiplot script" {
    const a = testing.allocator;
    var sp = Subplot.init(testing.io, a, 1, 2, .{ .term = "wxt", .width = 800, .height = 600 });
    defer sp.deinit();
    sp.title("Grid");
    const left = try sp.subplot(0, 0);
    try addLine(left);
    const path = "zig_gnuplot_subplot_dump_test.gp";
    defer removeFile(path);
    try sp.dump(path);
    const script = try readBack(a, path);
    defer a.free(script);
    try testing.expect(std.mem.startsWith(
        u8,
        script,
        "reset\nset terminal wxt size 800, 600 enhanced\nset multiplot layout 1,2 title 'Grid'\n",
    ));
    try expectBefore(script, "plot $d0_0", "set multiplot next\n");
    try expectBefore(script, "set multiplot next\n", "unset multiplot\n");
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, script, "set multiplot next\n"));
    try testing.expect(std.mem.endsWith(u8, script, "unset multiplot\n"));
}

test "Subplot.dump writes every populated cell" {
    const a = testing.allocator;
    var sp = Subplot.init(testing.io, a, 1, 2, .{ .term = "wxt" });
    defer sp.deinit();
    try addLine(try sp.subplot(0, 0));
    try addLine(try sp.subplot(0, 1));
    const path = "zig_gnuplot_subplot_full_dump_test.gp";
    defer removeFile(path);
    try sp.dump(path);
    const script = try readBack(a, path);
    defer a.free(script);
    try expectContains(script, "set multiplot layout 1,2\n");
    try expectNotContains(script, " title '");
    try expectContains(script, "plot $d0_0 using");
    try expectContains(script, "plot $d1_0 using");
    try expectNotContains(script, "set multiplot next");
    try expectBefore(script, "plot $d0_0", "plot $d1_0");
}

test "Subplot.dump without created figures writes an empty layout" {
    const a = testing.allocator;
    var sp = Subplot.init(testing.io, a, 2, 2, .{ .term = "wxt", .width = 800, .height = 600 });
    defer sp.deinit();
    const path = "zig_gnuplot_subplot_empty_dump_test.gp";
    defer removeFile(path);
    try sp.dump(path);
    const script = try readBack(a, path);
    defer a.free(script);
    try testing.expectEqualStrings(
        "reset\nset terminal wxt size 800, 600 enhanced\nset multiplot layout 2,2\nunset multiplot\n",
        script,
    );
}

const std = @import("std");

pub const FileTerm = struct {
    ext: []const u8,
    term: []const u8,
    inches: bool = false,
};

pub const file_terms = [_]FileTerm{
    .{ .ext = "png", .term = "pngcairo" },
    .{ .ext = "jpg", .term = "jpeg" },
    .{ .ext = "jpeg", .term = "jpeg" },
    .{ .ext = "gif", .term = "gif" },
    .{ .ext = "svg", .term = "svg" },
    .{ .ext = "pdf", .term = "pdfcairo", .inches = true },
    .{ .ext = "eps", .term = "epscairo", .inches = true },
};

pub fn fileTerm(path: []const u8) !FileTerm {
    for (file_terms) |t| {
        if (std.ascii.endsWithIgnoreCase(path, t.ext)) return t;
    }
    return error.UnsupportedFormat;
}

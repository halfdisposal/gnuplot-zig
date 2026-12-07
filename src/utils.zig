const std = @import("std");

pub fn is_string(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .pointer => |ptr| switch (ptr.size) {
            .slice => ptr.child == u8,
            .one => switch (@typeInfo(ptr.child)) {
                .array => |arr| arr.child == u8,
                else => false,
            },
            else => false,
        },
        .array => |arr| arr.child == u8,
        else => false,
    };
}

pub fn check_type(comptime T: type) bool {
    // std.debug.print("Data Info: {}\n", .{@typeInfo(@TypeOf(data))});
    const is_valid: bool = switch (@typeInfo(T)) {
        .array => |arr| scan: {
            if (arr.len == 0) {
                break :scan false;
            }
            // std.debug.print("Array Child: {}\n", .{@typeInfo(arr.child)});
            switch (@typeInfo(arr.child)) {
                .int => break :scan true,
                .float => break :scan true,
                else => break :scan false,
            }
        },
        .pointer => |ptr| switch (ptr.size) {
            .slice => scan: {
                // std.debug.print("Ptr Size: {}\n", .{@typeInfo(@TypeOf(ptr.size))});
                // std.debug.print("Ptr Slice: {}\n", .{@typeInfo(ptr.child)});
                switch (@typeInfo(ptr.child)) {
                    .int => break :scan true,
                    .float => break :scan true,
                    else => break :scan false,
                }
            },
            .one => switch (@typeInfo(ptr.child)) {
                .array => |arr| scan: {
                    if (arr.len == 0) {
                        break :scan false;
                    }
                    // std.debug.print("Ptr Child: {}\n", .{@typeInfo(ptr.child)});
                    // std.debug.print("Ptr One: {}\n", .{@typeInfo(arr.child)});
                    switch (@typeInfo(arr.child)) {
                        .int => break :scan true,
                        .float => break :scan true,
                        else => break :scan false,
                    }
                },
                else => false,
            },
            else => false,
        },
        else => false,
    };
    return is_valid;
}


pub fn check_float(comptime T: type) bool {
    // std.debug.print("Info: {}\n", .{@typeInfo(T)});
    return switch (@typeInfo(T)) {
        .comptime_float => true,
        .float => true,
        .pointer => |ptr| switch (ptr.size) {
            .one => switch (@typeInfo(ptr.child)) {
                .comptime_float => true,
                .float => true,
                else => false,
            },
            else => false,
        },
        else => false,
    };
}
pub fn check_int(comptime T: type) bool {
    // std.debug.print("Info: {}\n", .{@typeInfo(T)});
    return switch (@typeInfo(T)) {
        .comptime_int => true,
        .int => true,
        .pointer => |ptr| switch (ptr.size) {
            .one => switch (@typeInfo(ptr.child)) {
                .comptime_int => true,
                .int => true,
                else => false,
            },
            else => false,
        },
        else => false,
    };
}

pub fn check_vector(comptime T: type) bool {
    const valid = switch (@typeInfo(T)) {
        .vector => |v| switch (@typeInfo(v.child)) {
            .float, .int => true,
            else => false,
        },
        .pointer => |p| switch (p.size) {
            .one => switch (@typeInfo(p.child)) {
                .vector => |v| switch (@typeInfo(v.child)) {
                    .float, .int => true,
                    else => false,
                },
                else => false,
            },
            else => false,
        },
        else => false,
    };
    return valid;
}

fn VectorInfo(comptime T: type) struct { len: usize, child: type } {
    const vec_info = switch (@typeInfo(T)) {
        .vector => |v| v,
        .pointer => |p| switch (p.size) {
            .one => switch (@typeInfo(p.child)) {
                .vector => |v| v,
                else => @compileError("Needs @Vector or pointer to @Vector"),
            },
            else => @compileError("Needs single-item pointer to @Vector"),
        },
        else => @compileError("Needs @Vector or pointer to @Vector"),
    };

    switch (@typeInfo(vec_info.child)) {
        .float, .int => {},
        else => @compileError("Needs float or int vector element type"),
    }
    return .{ .len = vec_info.len, .child = vec_info.child };
}

pub fn VectorToArray(v: anytype) [VectorInfo(@TypeOf(v)).len]VectorInfo(@TypeOf(v)).child {
    const vec = switch (@typeInfo(@TypeOf(v))) {
        .vector => v,
        .pointer => v.*,
        else => unreachable,
    };
    return vec;
}


pub fn linspace(start: anytype, stop: anytype, comptime n: usize) [n]f64 {
    if (!((comptime check_float(@TypeOf(start))) | (comptime check_int(@TypeOf(start))))) {
        @compileError("@TypeOf(start) must be float or int");
    }
    if (!((comptime check_float(@TypeOf(stop))) | (comptime check_int(@TypeOf(stop))))) {
        @compileError("@TypeOf(stop) must be float or int");
    }
    const nf: f64 = @floatFromInt(n);
    const diff: f64 = (stop - start) / nf;
    var arr: [n]f64 = undefined;
    for (&arr, 0..) |*item, i| {
        const i_f: f64 = @floatFromInt(i);
        item.* = start + diff * i_f;
    }
    return arr;
}

pub fn vspace(start: anytype, stop: anytype, comptime n: usize) @Vector(n, f64) {
    if (!((comptime check_float(@TypeOf(start))) | (comptime check_int(@TypeOf(start))))) {
        @compileError("@TypeOf(start) must be float or int");
    }
    if (!((comptime check_float(@TypeOf(stop))) | (comptime check_int(@TypeOf(stop))))) {
        @compileError("@TypeOf(stop) must be float or int");
    }
    const nf: f64 = @floatFromInt(n);
    const diff: f64 = (stop - start) / nf;
    var arr: [n]f64 = undefined;
    for (&arr, 0..) |*item, i| {
        const i_f: f64 = @floatFromInt(i);
        item.* = start + diff * i_f;
    }
    return @as(@Vector(n, f64), arr);
}


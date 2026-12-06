# A Lightweight Gnuplot Wrapper in Zig - inspired by Matplotlib API

---

*Why??*

*I just love exploring languages and their ecosystem, particularly in numerical analysis and simulations, yeah its a wierd enough reason. But exploring zig I couldn't find a gnuplot wapper with api I like, so as a dev should do, I made one... The api is similar to matplotlib from Python. Although technically this packages is just a wrapper to convert the passed arrays and options into the command strings, but it does its job. Doesn't have much here as it is pretty simple to use. The below example demonstrate the features*

> [!WARNING]
> This is a highly personalized project and is in its early development stage. 
> Thus it is likely to be very unoptimized. 
> Although the API may not likely change much (mainly from introducing new options and plot types), the backend process calls may to make it more optimized.
> The package is currently going breaking changes. Please refer to commit `#d096a21` for the last stable version.

---

> [!WARNING]
> Only 2D line, bar and scatter plots are currently implemented, and the API may change as Zig 0.18 evolves.  
> Vectors as argument are supported (only f64 typed). 
> Couldn't figure out how to pass the vectors as references to the functions.

> [!NOTE]
> Image Showing Is Now Supported. 



# Installation
Fetch the repo
```bash
zig fetch --save git+https://github.com/halfdisposal/gnuplot-zig.git#HEAD
```
Include it in the `build.zig`
```zig
const gnuplot_dep = b.dependency("gnuplot_zig", .{
    .target = target,
    .optimize = optimize,
});
exe.root_module.addImport("gnuplot", gnuplot_dep.module("gnuplot_zig"));
```

# Building the examples
Examples are located at [examples](./examples) 
Build the examples by passing the example name into the Dexample option
```bash
zig build -Dexample=example1
```
Or run it directly via
```bash
zig build run -Dexample=example1
```

# Usage
## Basic Example
All plotting involves the same syntax with only changes in the functions called.
```zig
const std = @import("std");
const gnuplot = @import("gnuplot");
const Io = std.Io;

const Figure = gnuplot.Figure;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var fig = Figure.init(io, gpa, .{.term = "windows", .width = 1024, .height = 750});
    defer fig.deinit();

    const x = [_]i32{1, 2, 3, 4, 5};
    const y1 = [_]i32{1, 2, 3, 4, 5};
    const y2: @Vector(5, f64) = .{1.0, 2.0, 3.0, 4.0, 5.0}; // Only supported for f64
    try fig.xlabel("x", .{});
    try fig.ylabel("y", .{});
    try fig.grid();
    try fig.plot(&x, &y1, .{.label = "line - array"});
    try fig.scatter(&x, &y1, .{.label = "points - array", .color = "red"});
    try fig.bar(y2, .{.label = "bar - vector"});
    try fig.show();
}
```

## Gnuplot not on path
If gnuplot is not on path, supply the path via the `.gnuplot` option in initializing the Figure

| Option | Functionality |
|--------|---------------|
|`.term` | set up the terminal |
|`.width`| set up the width of figure |
|`.height`| set up the height of figure |
|`.gnuplot`| set up the gnuplot path |


```zig
try fig = Figure.init(io, gpa, .{.term = "qt", .width = 1024, .height = 750, .gnuplot = "gnuplot"});
```

## Line Plot

| Option | Functionality |
|--------|---------------|
| label | plot label |
| color | plot color |
| linewidth | plot line width |
| linetype | plot line type (standard indexing from gnuplot) |
| points | if points should be ploted `linepoints` |
| pointsize | pointsize if linepoints is used |
| pointstyle | pointstyle if linepoints is used |
| pointinterval | pointinterval if linepoints is used |
| pointnumber | total points to plot if linepoints is used (-1.0 for automatic) |

```zig
try fig.plot(&x, &y, .{.label = "line 1", .color = "red", .linewidth = 1.0, .linetype = 1, .points = false, .pointsize = 1.5, .pointstyle = 7, .pointinterval = 2.0, .pointnumber = -1.0});
```


## Scatter Plot

| Option | Functionality |
|--------|---------------|
| label | plot label |
| color | points color |
| pointsize | pointsize for scatter points |
| pointtype | pointtype to use (standard gnuplot indexing) |

```zig
try fig.scatter(&x, &y, .{.label = "points", .color = "red", .pointsize = 1.5, .pointstyle = 7});
```

## Bar Plot

| Option | Functionality |
|--------|---------------|
| label | plot label |
| color | box color |
| boxwidth | box width |
| alpha | alpha transparency for the boxes |
| border | whether to have border |
| ticks | custom ticks in x axis (array of strings) |

```zig
try fig.bar(&data, .{.label = "bar", .color = "red", .boxwidth = 0.5, .alpha = 0.5, .border = false, .ticks = .{"A", "B", ...});
```


## Vector Simd Input

```zig
const x: @Vector(100, f64) = gnuplot.vspace(0.0, 6.28, 100);
const y: @Vector(100, f64) = @sin(x);
try fig.plot(x, y, .{.label = "line 1"});
}
```

## Image Showing
| Option | Functionality |
|--------|---------------|
| title | plot label |
| rgbformulae | cmap to be used {r, g, b} |
| cblabel | colorbar label |

```zig
const image = [_]f64{...};
try fig.imshow(&image, 64, 64, .{.title = "Image", .rgbformulae = .{33, 10, 10}, .cblabel = "colorbar"});
try fig.imshow("image.png", .{});
```

## Utils
```zig
const t = try gnuplot.linspace(0.0, 1.0, 1000); // Only takes f64
const v: @Vector(1000, f64) = try gnuplot.vspace(0.0, 1.0, 1000); // Only takes f64

```

## Showcase
![gnuplot-zig example plot](fig.png)

Each plot command is accompanied by a struct with options for the plot. Currently only 2D line and scatter plot are supported.
**Saving To File**
```zig
try fig.savefig("file.png");
```
Supported Files `png, jpg, jpeg, svg, pdf, gif, eps`

# Features
- **Lazy Evaluation**: No Commands (gnuplot side) is evaluated unless `fig.show()` or `fig.savefig(...)` is called.

# TODO
- [ ] Subplots
- [ ] 3D Plotting
- [ ] Animation

I will try to keep the api as similar as possible to *matplotlib*, atleast where ever possible. 

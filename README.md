# Illumination

A software vector renderer in Omega. It takes directed edges and produces antialiased coverage spans, A8 masks or premultiplied RGBA8 pixels. All buffers belong to the caller. The renderer needs no allocator, window system, font parser or GPU.

[Design, host adaptation and extension guide](DESIGN.md)

## Run the tests

Run `./check.sh` with `omega` on PATH, or set `OMEGA` to the compiler executable. The native tests build offline and generate their geometry in memory. The exit code identifies the first failing group in [tests/main.omg](tests/main.omg).

## Draw a path

[tests/build.omg](tests/build.omg) shows how to import the package using a local dependency. Use the path to the root directory containing [build.omg](build.omg) in your build plan.

```omega
use {illumination}/path.omg as path;
use {illumination}/pen.omg as pen;
use {illumination}/draw.omg as draw;

// Draw a blue arch in a 32 x 24 pixel buffer.
machine arch(dst: @mutable [u8]) -> bool8 terminates? {
    mutable edges: [|path|::Edge; 64];
    mutable work: [i32; 97];
    let s: |draw|::Surface = |draw|::surface(32u64,24u64,128u64);
    let a: |pen|::Pen = |pen|::begin(128,1280);
    let b: |pen|::Pen = |pen|::quad_to(@mutable edges[..],a,1024,-768,1920,1280);
    let c: |pen|::Pen = |pen|::close(@mutable edges[..],b);
    transition c.count <= edges.length {
        true -> |draw|::fill(dst,s,@edges[..c.count],false,0x237cd4ffu32,@mutable work[..]),
        false -> false
    }
}
```

Coordinates grow right and down. **Path coordinates use 64 units per pixel.** A pen holds the current point, contour start and edge count. Pass each returned pen to the next command. Close contours explicitly before filling. `move_to` starts another contour and leaves the old one open. Call `path.line`, `path.quad` or `path.cubic` directly when a decoder already knows the start point.

An append returns `path.FULL` as the new count on insufficient space. Discard any partial output and retry with more storage. Check the count before slicing. The fill rule is nonzero winding for `false` and even-odd for `true`.

## Compose pixels

- `draw.surface(width,height,stride)` describes the output dimensions in pixels and the row stride in **bytes**. Provide at least `stride * height` bytes including the last row's padding.
- `draw.clip` intersects a half-open rectangle with the current clip. The origin stays fixed. Clip coordinates, rectangle dimensions and mask origins are **whole pixels**.
- `draw.fill` composites a path directly into RGBA8. Pass a straight `0xRRGGBBAA` color. Destination bytes are premultiplied red, green, blue and alpha in that order. Source-over blending operates in the supplied channel space.
- `draw.rect` bypasses edge storage for solid and rounded rectangles. Zero radius gives square corners. Positive radii clamp to half the smaller dimension.
- `draw.coverage` writes nonzero coverage into A8 storage. Clear it first for a standalone mask. `draw.mask` colors and composites an A8 mask at a pixel origin. This lets a client reuse a glyph mask in several colors.
- Allocate `edges.length + surface.width + 1` signed 32-bit scratch cells for `fill` or `coverage`. Reuse the same storage across draws. The two functions limit work to the clipped path bounds.

Drawing returns `false` for invalid dimensions, insufficient storage or an out-of-range path. Empty clips succeed without writing pixels. Surface dimensions are bounded at 1,048,576 pixels per axis. Strides must fit in 32 bits. Edge coordinates must lie within ±536,870,912 path units. The renderer accepts up to 1,073,741,823 edges subject to available storage.

## Geometry and coverage

[transform.omg](transform.omg) uses a 16.16 linear matrix and a translation in path units. `compose(outer,local)` applies the local transform first. Map control points into device space before flattening when scaling curves. `transform_edges` can reposition an existing outline in place.

[stroke.omg](stroke.omg) expands centerlines into strips with round joins and caps. Provide a positive radius in path units up to 67,108,864 and a separate edge buffer. Treat `FULL` as failure. Fill the entire output once using nonzero winding to avoid darkening overlapping pieces. `disk` appends a circle using four cubic quadrants.

[raster.omg](raster.omg) separates coverage from paint. Each row uses eight vertical samples and measures horizontal overlap in 1/64 pixel units. It sorts edge crossings, applies winding before clipping and records interval endpoints in a difference buffer. The resulting spans can drive a custom paint or pixel format.

1. Check `bounds(edges).valid` once and intersect the bounds with the target.
2. Call `row(edges,work,left,right,y,even_odd)` for each visible row. Start `x` at `left` and the running sum at zero.
3. Call `span(work,edges.length,x,right,sum)`. Use its alpha for the half-open range from `x` to `end`. Carry `end` and `sum` into the next call until reaching `right`.

The current CPU backend visits every edge for each sample within the clipped bounds. Insertion sorting favors small contours. Large paths with many simultaneous crossings can be expensive. Edge binning and a GPU backend remain future work.

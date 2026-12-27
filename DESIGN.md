# Illumination design and extension guide

Illumination is the software rasterizer. A client can draw a rectangle directly, composite a cached A8 glyph or take over painting after coverage calculation. No operation needs a window, a font parser or a particular GPU API. The client owns the destination and all scratch space.

## From a path to pixels

| Stage | Implementation | Contract |
| --- | --- | --- |
| Geometry | [pen](pen.omg), [path](path.omg), [transform](transform.omg), [stroke](stroke.omg) | Directed straight edges in signed 26.6 device coordinates. Transform curve controls before flattening. |
| Coverage | [raster](raster.omg) | Bounds, scanline crossings and constant-alpha spans. Choose even-odd or nonzero winding. |
| Paint | [draw](draw.omg), [pixels](pixels.omg) | Half-open clipping, rounded rectangles, A8 masks and premultiplied RGBA8 source-over. |
| Presentation | Consumer | Frame lifetime, native pixel packing, DPI, damage, window and display backend. |

The division between coverage and paint is deliberate. A gradient changes the color along a covered span. A different pixel format changes the destination write. Neither requires a new implementation of curve intersection. Use the direct rectangle and mask paths for common UI work.

The CPU path samples eight subrows per pixel row and computes horizontal interval coverage in 1/64 pixel units. Winding is evaluated before clipping. A contour enclosing the viewport can cover every visible pixel even when every vertical edge is outside the clip. Keep that case when optimizing.

## Host adaptation

[Squalr-Omega's software surface](https://github.com/CathedralOS/Squalr-Omega/blob/9f3c9f511039707dda0eb54a089102d8b7ccdc47/squalr/src/ui/draw/software_surface.omg) at revision `9f3c9f5` stores native handles and painting state. Illumination's `Surface` describes a buffer and clip. An integer device handle cannot serve as the borrowed byte slice. Keep acquisition, native resources and presentation in the application.

1. Begin with one offscreen panel or icon. Allocate a reusable RGBA8 buffer with stride in **bytes**. For a tightly packed surface use `4 * width`. Supply the byte slice separately on every draw. Keep it alive through any synchronous use.
2. Convert geometry at the boundary. Rectangles take integer device pixels. Paths take those pixels multiplied by 64. A clip restricts writes while preserving the original device origin. Keep the full geometry of a rounded rectangle so a clipped edge does not become a new corner.
3. Convert [COLORREF widget colors](https://github.com/CathedralOS/Squalr-Omega/blob/9f3c9f511039707dda0eb54a089102d8b7ccdc47/squalr/src/ui/draw/cairo/surface.omg) to straight `0xRRGGBBAA` using the [Manuscript adapter](https://github.com/CathedralOS/Manuscript/blob/main/DESIGN.md#first-change-to-try). Apply opacity once. The destination stores **premultiplied bytes** in R, G, B, A order.
4. Compare the result against the existing provider with a non-gray swatch, a clipped corner and a translucent overlay. Composite over the intended background before exporting an opaque frame. [Squalr's presenter](https://github.com/CathedralOS/Squalr-Omega/blob/9f3c9f511039707dda0eb54a089102d8b7ccdc47/squalr/src/ui/draw/frame_presentation.omg) takes one word per pixel. Pack the channels explicitly as in the [native example](https://github.com/CathedralOS/Manuscript/blob/main/examples/specimen/desktop/main.omg). Reinterpreting the byte buffer as native words can swap red and blue.
5. Keep the previous working presentation path while measuring a complete frame. Record conversion and upload costs separately from raster time. For partial repaint, include old and new bounds and restore the underlying layers before blending again.

### Conversion checks

| Widget input | Straight paint | Bytes after drawing on transparent black at full coverage |
| --- | --- | --- |
| COLORREF `0x00563412`, opacity 255 | `0x123456ff` | `12 34 56 ff` |
| COLORREF `0x00563412`, opacity 128 | `0x12345680` | `09 1a 2b 80` |

For the first row, the opaque RGB word is `0x00123456`. An A8 mask stores only coverage. Zero the mask before generating it. [Scribe's optional bridge](https://github.com/CathedralOS/Scribe/blob/main/PAINT.md) is an example of a producer that can reuse one outline across colors.

## How to extend the renderer

- **Custom paint.** Use the [row and span protocol](README.md#geometry-and-coverage). Start each row with sum zero at its clipped left edge. Feed back the returned `sum` and `end` until the right edge. Skip zero coverage. Combine paint alpha with coverage once. A host can prototype a gradient this way before proposing a shared primitive.
- **Geometry.** Add a shape or stroke expansion alongside the existing edge producers. Detect `path::FULL` before slicing or painting. A partial contour can change winding everywhere. Retry with more storage from the beginning of the path.
- **Performance.** The present CPU backend examines every edge per sample within the bounds. A useful next experiment is bucketing edges by active row. Measure small icons and large paths separately. Test shared vertices, mirrored curves, holes and negative coordinates against the current implementation.
- **GPU backend.** This is future work. Start from the geometry, fill rule, ordered paints and clip semantics. A backend can choose a different raster algorithm. CPU scratch buffers, native device handles and a particular graphics API need no place in the shared path representation. Keep the software renderer usable on its own and use its output as a comparison image.

Keep widget state and damage scheduling in [Manuscript](https://github.com/CathedralOS/Manuscript/blob/main/DESIGN.md), contour decoding in [Scribe](https://github.com/CathedralOS/Scribe/blob/main/DESIGN.md), and device creation in the host. A new package is justified when it has an independent consumer or backend dependency.

## Verification

Run `./check.sh` and add a generated case to [tests/main.omg](tests/main.omg). Include a padded odd stride, clipped geometry, empty output, insufficient storage and both opaque and translucent paint when relevant. Check untouched padding and pixels outside the clip. Keep the [documented size and scratch bounds](README.md) synchronized with changes. For UI-facing work run [Manuscript's headless replay](https://github.com/CathedralOS/Manuscript/blob/main/SPECIMEN.md) as a consumer test.

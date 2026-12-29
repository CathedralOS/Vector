# Working in Vector

Read [DESIGN.md](DESIGN.md). Vector exports the `illumination` package. Start at `draw.omg` for surfaces, `path.omg` for path construction and `raster.omg` for coverage.

- Keep paths, stroking, rasterization and pixel compositing separate. Preserve caller-owned buffers, clipping, stride validation and premultiplied channel math.
- Keep the library independent of window, font and GPU code. Distinguish fixed-point coordinates, pixel offsets and byte counts in names and contracts.

## Keep changes easy to follow

- Give each subsystem one obvious starting file named for the subsystem or its driver. Link back to its caller and forward to the next steps in a short header or local README when imports alone leave that unclear. Avoid circular imports for navigation.
- Aim for 3–8 distinct choices per level. Flat catalogs of interchangeable commands, instructions or tests are fine. Split mixed responsibilities behind meaningful entry points. Skip empty forwarding layers.
- Name parameters, locals and import aliases by role. Avoid single letters and generic numbered names. Preserve public field names and established technical vocabulary.
- Reuse an Omega domain for a recurring invariant. Validate at the boundary and carry the refined value through helpers. Keep relational bounds tied to their actual buffers. Introduce a domain with its first consumer.
- Update imports, links and examples in the same change. Keep refactors behavior-preserving and separate from new features.

## Verification

Run `./check.sh` or build `tests/build.omg` offline and run the emitted test program. Add coverage for empty clips, short buffers, edge rounding or opacity when affected. Check Scribe and Gui consumers after public changes.

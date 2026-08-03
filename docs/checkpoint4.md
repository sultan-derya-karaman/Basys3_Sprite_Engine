# Checkpoint 4 - Sprite Renderer

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Objective

Replace `pixel_generator`'s hardcoded geometric square with a real renderer
that reads pixel data from `sprite_rom`. One static, centered, 32x32 sprite -
no movement, no animation, no multiple sprites, no transparency, no scaling.

## Rendering pipeline

```
   pixel_x_i, pixel_y_i, video_on_i
              |
              v
        sprite_renderer.vhd
        - bounding-box check (in_sprite)
        - screen coords -> local sprite coords
              |
              v  sprite_x_local, sprite_y_local (only meaningful when in_sprite)
          sprite_rom.vhd
              |
              v  sprite_bit
        sprite_renderer.vhd
        - white when (video_on AND in_sprite AND sprite_bit)
        - black otherwise
              |
              v
         red_o / green_o / blue_o
```

## Architecture

- `sprite_renderer` (new) does the screen-to-local coordinate translation,
  the bounding-box check, and instantiates `sprite_rom`.
- `sprite_rom` (Checkpoint 3) is unmodified - still knows nothing about
  screen coordinates or VGA timing, only local sprite coordinates.
- `pixel_generator` becomes a thin pass-through: same external interface
  (`pixel_x_i`/`pixel_y_i`/`video_on_i` -> `red_o`/`green_o`/`blue_o`) as
  before, body replaced with a single `sprite_renderer` instantiation.
- `basys3_top` is **unmodified** - it only ever talked to `pixel_generator`'s
  stable interface, never to its internals, so the entire rendering swap
  underneath is invisible to it. This is exactly the payoff of the interface
  boundary established back in Checkpoint 2.

## Design decisions

- **`pixel_generator` kept as a wrapper rather than removed**: `basys3_top`
  should have one stable "what color is this pixel" entry point regardless
  of what's behind it. Removing `pixel_generator` and instantiating
  `sprite_renderer` directly from `basys3_top` would have worked
  functionally, but would tie `basys3_top` to renderer-specific generics
  (`g_SPRITE_SIZE`) instead of a generic "pixel decision" interface -
  a bad trade for a project meant to keep growing this pipeline.
- **Local coordinates computed unconditionally, gated by `in_sprite` in the
  final mux** - simpler than trying to avoid the subtraction outside the
  box (which would need extra logic to prevent unsigned underflow, for no
  real benefit: the result is combinationally cheap and only the final color
  decision matters).
- **`g_SQUARE_SIZE` renamed to `g_SPRITE_SIZE`** in `pixel_generator` (and
  `sprite_renderer`) - the parameter no longer describes an arbitrary
  square, it sizes the fixed 32x32 ROM sprite. `basys3_top` uses no generic
  overrides, so this rename has zero impact on it - verified by checking its
  instantiation before making the change.

## Rejected alternatives

- **`sprite_renderer` instantiated directly in `basys3_top`, removing
  `pixel_generator`** - rejected; see "kept as a wrapper" above.
- **Skip re-deriving `pixel_generator_tb`'s expected-color model** - the old
  testbench encoded a square's geometry, which is no longer what the module
  produces; re-running it unmodified would either fail (correctly, but for a
  reason the diff doesn't explain) or falsely appear to test the real
  behavior if only the generic name were patched. Rewrote its reference
  model to match `sprite_renderer_tb`'s circle geometry instead.
- **Conditionally instantiating `sprite_rom` only "when needed"** - not
  meaningful in synthesizable RTL; `sprite_rom` is a single always-present
  combinational instance. "Access only for pixels inside the sprite" is
  satisfied at the semantic level (the bounding-box check gates whether
  `sprite_bit` affects the output), not by trying to make the ROM lookup
  itself conditional in hardware.

## Verification

- `tb/sprite_renderer_tb.vhd`: exhaustive sweep over a synthetic 40x36
  screen x 2 `video_on` states (2,880 checks), expected values computed
  independently via the same filled-circle geometry as `sprite_rom_tb`,
  applied through the coordinate translation the renderer is expected to
  perform - `PASS: sprite_renderer verified exhaustively over 40x36 screen x 2 video_on states (sprite at x=[4,35] y=[2,33])`
- `tb/pixel_generator_tb.vhd` rewritten to match `pixel_generator`'s new
  delegated behavior (same circle-geometry model, same synthetic screen) -
  `PASS: pixel_generator verified exhaustively over 40x36 screen x 2 video_on states (sprite at x=[4,35] y=[2,33])`
- Full regression: `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`,
  `sprite_rom_tb`, `basys3_top_tb` all still `PASS`.

All seven testbenches run clean, zero assertion failures, via
`xvhdl` -> `xelab` -> `xsim`.

## Vivado project integration

`create_project.tcl` needed no changes (wildcard glob over `src/*.vhd` /
`tb/*.vhd`). Verified by deleting `vivado_project/` entirely and
regenerating it from `create_project.tcl` alone: `sprite_renderer.vhd`
appears in the `sources_1` fileset with `USED_IN_SYNTHESIS = 1` and
`USED_IN_SIMULATION = 1`, and `sprite_renderer_tb.vhd` appears in `sim_1`.
No manual "Add Sources" step required.

## Status

Not yet tested on hardware. Expected result once programmed: black screen
with one centered white 32x32 filled circle (replacing Checkpoint 2's
square) - see [README](../README.md#building-and-running-on-hardware) for the
hardware test procedure.

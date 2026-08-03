# Checkpoint 5 - Sprite Controller

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Objective

A reusable module that owns the sprite's position and enable state, so that
information no longer needs to be hardcoded inside `sprite_renderer`. For
now the position is static (centered) and `sprite_enable` is always '1' -
this checkpoint is purely about establishing the interface boundary, not
about adding movement, buttons, animation, or collision.

## Architecture

```
                    pixel_generator.vhd
   +---------------------------------------------------------------+
   |                                                                |
   |   sprite_controller.vhd                                       |
   |   (generics: screen size, sprite size)                        |
   |         sprite_x ---------+                                   |
   |         sprite_y ---------+---> sprite_renderer.vhd            |
   |         sprite_enable ----+     (generic: sprite size only)    |
   |                                       |                        |
   |   pixel_x_i/pixel_y_i/video_on_i -----+---> red_o/green_o/blue_o
   |                                                                |
   +---------------------------------------------------------------+
```

`pixel_generator`'s external interface (ports and generics) is unchanged
from Checkpoint 4 - `basys3_top` required zero modifications.

## Module

### `sprite_controller` (`src/sprite_controller.vhd`)

| Port            | Dir | Description                              |
|-----------------|-----|--------------------------------------------|
| `sprite_x`      | out | sprite's top-left column on screen        |
| `sprite_y`      | out | sprite's top-left row on screen           |
| `sprite_enable` | out | '1' when the sprite should be drawn       |

Generics: `g_H_VISIBLE`, `g_V_VISIBLE`, `g_SPRITE_SIZE` (same names/defaults
as `pixel_generator`'s, which forwards them here). Purely combinational,
constant outputs - no clock or reset needed for static position.

## Design decisions

- **Position removed from `sprite_renderer` entirely, not just
  parameterized differently**: `sprite_renderer` previously computed
  `c_SPRITE_LEFT`/`c_SPRITE_TOP` from `g_H_VISIBLE`/`g_V_VISIBLE`. Both
  generics are now gone from `sprite_renderer` - it no longer needs to know
  screen size at all, only `sprite_x_i`/`sprite_y_i` (given) and
  `g_SPRITE_SIZE` (to know its own footprint). This is a stricter
  separation than "make position configurable" - `sprite_renderer` is now
  agnostic to *how* position is decided, whether that's a static center, a
  button-driven register, or a game-logic module several checkpoints away.
- **`sprite_controller` instantiated inside `pixel_generator`, not
  `basys3_top`**: keeps the change local. `pixel_generator` is already the
  established "everything about deciding this pixel's color" boundary
  (Checkpoint 2); `sprite_controller` and `sprite_renderer` are both
  internal to that boundary. Exposing sprite position at `basys3_top` would
  only make sense once something *outside* `pixel_generator` needs to
  influence it (e.g. buttons, in a future checkpoint) - premature now.
- **`sprite_enable_i` added to `sprite_renderer` even though it's always
  '1' today**: the requirement explicitly asks for this output from
  `sprite_controller` and for `sprite_renderer` to consume it, so the gating
  logic is real now (verified by testbench) rather than deferred - unlike
  the earlier `clk_i`/`rst_i` situation on `pixel_generator`, this port has
  an actual consumer today (`sprite_controller` drives it, `sprite_renderer`
  gates on it), it's just that the driven value happens to be constant.

## Rejected alternatives

- **Position generics on `sprite_renderer` instead of ports** - rejected;
  generics are elaboration-time constants, and a future movement checkpoint
  needs `sprite_x`/`sprite_y` to change at runtime. Ports were the only
  option that doesn't need revisiting later.
- **`sprite_controller` exposed at the `basys3_top` level now, in
  anticipation of buttons** - rejected as premature; nothing outside
  `pixel_generator` needs sprite position yet, and this checkpoint
  explicitly excludes buttons. When that checkpoint arrives, promoting
  `sprite_controller`'s instantiation up to `basys3_top` (or wiring inputs
  into it) is a small, localized change - not worth doing speculatively.

## Verification

- `tb/sprite_controller_tb.vhd`: checks the centering formula against two
  different generic combinations (default 640x480x32 and a synthetic
  40x36x32) plus `sprite_enable` - `PASS: sprite_controller verified - centering formula correct for two generic combinations, sprite_enable always '1'`
- `tb/sprite_renderer_tb.vhd` rewritten: drives `sprite_x_i`/`sprite_y_i`/
  `sprite_enable_i` directly (playing `sprite_controller`'s role without
  depending on it) instead of relying on now-removed screen-size generics.
  Exhaustive sweep as before, plus a new check that `sprite_enable_i = '0'`
  forces black even where the sprite would otherwise be lit -
  `PASS: sprite_renderer verified exhaustively over 40x36 screen x 2 video_on states (sprite at x=[4,35] y=[2,33]) plus sprite_enable_i gating`
- `tb/pixel_generator_tb.vhd`: **unmodified**, still passes - confirms
  `pixel_generator`'s external interface truly didn't change.
- Full regression: `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`,
  `sprite_rom_tb`, `basys3_top_tb` all still `PASS`.

All eight testbenches run clean, zero assertion failures, via
`xvhdl` -> `xelab` -> `xsim`.

## Vivado project integration

`create_project.tcl` needed no changes (wildcard glob). Verified by deleting
`vivado_project/` entirely and regenerating it from `create_project.tcl`
alone: `sprite_controller.vhd` appears in the `sources_1` fileset with
`USED_IN_SYNTHESIS = 1` and `USED_IN_SIMULATION = 1`, and
`sprite_controller_tb.vhd` appears in `sim_1`. No manual "Add Sources" step
required.

## Status

Behaviorally identical on hardware to Checkpoint 4 - same centered circle,
same position. This checkpoint is a pure architecture change (introducing
the position/enable interface boundary), not a visible one.

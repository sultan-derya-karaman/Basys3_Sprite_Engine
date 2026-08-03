# Checkpoint 2 - Sprite ROM (first visible object: pixel_generator)

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Goal

Draw the first visible thing: a black screen with one centered 32x32 white
square, decided purely from `pixel_x`/`pixel_y`/`video_on`. No ROM, no
sprites yet - this checkpoint proves the color-decision boundary of the
architecture before anything more complex sits behind it.

## Module

### `pixel_generator` (`src/pixel_generator.vhd`)

| Port         | Dir | Description                                    |
|--------------|-----|-------------------------------------------------|
| `pixel_x_i`  | in  | current column (from `vga_timing`)              |
| `pixel_y_i`  | in  | current row (from `vga_timing`)                 |
| `video_on_i` | in  | '1' during the visible area                     |
| `red_o`      | out | 4-bit red channel                               |
| `green_o`    | out | 4-bit green channel                              |
| `blue_o`     | out | 4-bit blue channel                              |

No `clk_i`/`rst_i` - the module is purely combinational, so it has no state
to clock or reset.

Generics: `g_H_VISIBLE`, `g_V_VISIBLE`, `g_SQUARE_SIZE` (default 640, 480, 32
-> a 32x32 square centered on a 640x480 screen).

## Architecture

`vga_timing` and `pixel_generator` connect through exactly one data path:
`pixel_x`/`pixel_y`/`video_on`, all `vga_timing` outputs feeding
`pixel_generator` inputs. Neither module has a port referencing the other's
internals - `vga_timing` has no idea color exists, `pixel_generator` has no
idea sync pulses exist. A future sprite renderer swaps in at the same three
inputs / three outputs without touching `vga_timing` or changing the shape
of `basys3_top`'s wiring.

## Why this design

- **Purely combinational, no pipeline register**: `vga_timing`'s
  `hsync_o`/`vsync_o`/`pixel_x_o`/`pixel_y_o` are all derived from the same
  registered counters in the same cycle - they're already phase-aligned.
  Keeping `pixel_generator` combinational preserves that alignment; adding a
  register would shift color one cycle out of phase with sync unless
  compensated elsewhere.
- **Region comparators, not a mask**: the square is four `>=`/`<=` compares
  against generic-derived bounds. This is the same technique a future
  sprite's bounding-box check will use, so this checkpoint doubles as the
  template for that logic.
- **No `clk_i`/`rst_i`**: an earlier draft carried these two ports
  unused, anticipating a future stateful renderer. Removed - a module should
  only expose the ports its current implementation needs; when a future
  renderer actually needs a clock (e.g. for ROM read latency), it gets added
  then, at every call site, as part of that change.

## Alternatives considered and rejected

- **Bitmap/ROM-defined shape** - explicitly out of scope for this
  checkpoint (that's Checkpoint 2's namesake but arrives properly in
  Checkpoint 3 with real sprite data); a single square doesn't need memory,
  and comparators are cheaper and clearer for one static shape.
- **Registered color output** - rejected; see phase-alignment reasoning
  above. Worth revisiting once a renderer's internal pipeline (e.g. ROM read
  latency) forces `pixel_x`/`pixel_y` to be delayed to match - at that point
  the whole chain's alignment gets re-derived together, not patched here.
- **Hardcoded pixel bounds** - rejected in favor of generics tied to
  `g_H_VISIBLE`/`g_V_VISIBLE`/`g_SQUARE_SIZE`, so screen size and square size
  aren't magic numbers duplicated between modules.

## Simulation results

- `tb/pixel_generator_tb.vhd`: exhaustive sweep over an 8x6 synthetic screen
  x 2x2 square x both `video_on` states (96 checks) -
  `PASS: pixel_generator verified exhaustively over 8x6 screen x 2 video_on states (square at x=[3,4] y=[2,3])`
- Regression (Checkpoints 0-1 testbenches re-run against current sources):
  `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`, `basys3_top_tb` all
  still `PASS`.

All run clean, zero assertion failures, via `xvhdl` -> `xelab` -> `xsim`.

## Hardware test procedure

Same flow as Checkpoints 0-1. **Expected result**: a black screen with one
centered white 32x32 square. See
[README](../README.md#building-and-running-on-hardware) for full steps.

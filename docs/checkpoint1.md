# Checkpoint 1 - VGA Infrastructure

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Goal

Reusable VGA timing core: `hsync`/`vsync` + pixel coordinates + `video_on`, no
pixel data, no color. Everything after this checkpoint (renderer, sprites,
collision) consumes `pixel_x`/`pixel_y`/`video_on` without knowing anything
about VGA electrical timing.

## Modules

### `pixel_clock` (`src/pixel_clock.vhd`)

100 MHz -> ~25 MHz (divide-by-4 + `BUFG`). Board-agnostic (any Series-7 part).

| Port          | Dir | Description                          |
|---------------|-----|---------------------------------------|
| `clk_i`       | in  | 100 MHz                               |
| `rst_i`       | in  | sync, active-high, `clk_i` domain     |
| `clk_pixel_o` | out | ~25 MHz, buffered                     |

### `vga_timing` (`src/vga_timing.vhd`)

Generic counter-based timing generator. Defaults to 640x480@60Hz.

| Port         | Dir | Description                                    |
|--------------|-----|-------------------------------------------------|
| `clk_i`      | in  | pixel clock domain                              |
| `rst_i`      | in  | sync, active-high, `clk_i` domain               |
| `hsync_o`    | out | active-low horizontal sync                      |
| `vsync_o`    | out | active-low vertical sync                        |
| `video_on_o` | out | '1' during the visible area                     |
| `pixel_x_o`  | out | current column, valid range when `video_on_o`='1' |
| `pixel_y_o`  | out | current row, valid range when `video_on_o`='1'    |

Generics: `g_H_VISIBLE/FRONT/SYNC/BACK`, `g_V_VISIBLE/FRONT/SYNC/BACK` (defaults = 640x480@60Hz).

## Architecture

See the ASCII diagram in the Checkpoint 1 discussion / chat log. Summary:
`CLK100MHZ` drives the existing heartbeat path (unchanged) and `pixel_clock`;
`pixel_clock`'s output drives a second reset synchronizer and `vga_timing`.
`video_on`/`pixel_x`/`pixel_y` are generated but not yet consumed - reserved
for the Sprite Renderer (Checkpoint 3).

## Simulation results

- `tb/pixel_clock_tb.vhd`: `PASS: pixel_clock verified - divide-by-4 ratio and 50% duty cycle correct`
- `tb/vga_timing_tb.vhd`: `PASS: vga_timing verified for 2 full frames (10x6 synthetic timing)`
- `tb/basys3_top_tb.vhd` (Checkpoint 0 regression): still `PASS` - unaffected by these additions.

All run clean, zero assertion failures, via `xvhdl` -> `xelab` -> `xsim`.

## Hardware test procedure

No color output yet, so the expected result is a black screen with the
monitor reporting a valid, locked 640x480@60Hz signal (no "no signal" /
"out of range" message). See [README](../README.md#building-and-running-on-hardware)
for full steps.

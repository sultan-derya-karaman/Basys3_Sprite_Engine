# Project Summary - Basys3_Sprite_Engine

A reusable VHDL sprite/graphics engine for the Digilent Basys3
(Artix-7 XC7A35T), built checkpoint by checkpoint, ending in a minimal
playable game: a button-driven animated sprite, a fixed obstacle sprite,
collision detection, a game state machine, and a score on the seven-segment
display.

## Module inventory

15 synthesizable modules, ~1500 lines of RTL. Each has its own dedicated
self-checking testbench except `sprite_instance` (see Known gaps).

### Infrastructure

| Module | Role |
|---|---|
| `clock_divider` | Generic tick generator. Reused 6x: heartbeat, pixel-clock stage, debounce, movement pacing, animation pacing, GAME_OVER timeout, display refresh. |
| `pixel_clock` | 100 MHz -> 25 MHz VGA pixel clock (divide-by-4 + BUFG). |
| `vga_timing` | Generic VGA timing: hsync/vsync, `pixel_x`/`pixel_y`, `video_on`. Defaults to 640x480@60. Knows nothing about color. |
| `input_controller` | Synchronizes and debounces the five buttons into semantic `move_*`/`reset_request` levels. |

### Graphics path

| Module | Role |
|---|---|
| `sprite_rom` | 2 animation frames of a 32x32 monochrome bitmap. Addressed only by local sprite coordinates + frame index. |
| `sprite_instance` | Per-sprite bounding-box test + ROM lookup -> "is this sprite opaque here?". |
| `sprite_renderer` | Combines sprite instances into the final RGB. Currently 2 instances, OR-ed. |
| `pixel_generator` | Stable "what color is this pixel" boundary that `basys3_top` talks to. Wires the sprite manager to the renderer. |

### Game logic

| Module | Role |
|---|---|
| `sprite_controller` | One sprite's position, enable, and animation frame. Movement, boundary clamping, opposite-direction cancellation. |
| `sprite_manager` | Owns the sprite set (2 controllers), gates movement by FSM state, hosts collision detection and the FSM. |
| `collision_detector` | AABB overlap between two sprites. |
| `game_fsm` | PLAYING / GAME_OVER, with a ~1 s self-exiting timeout. |
| `score_counter` | Edge-counted, saturating score. |

### Board

| Module | Role |
|---|---|
| `seven_seg_driver` | 4-digit multiplexed hex display. |
| `basys3_top` | The only module that knows physical pin names. |

## Architecture principles that held up

- **One job per module.** `sprite_rom` never learned what a screen is;
  `vga_timing` never learned what color is; `sprite_instance` never learned
  what "frame" means semantically.
- **A stable interface boundary.** `pixel_generator`'s external ports barely
  moved across ten checkpoints of churn behind it - square -> ROM sprite ->
  animated -> two sprites -> refactored renderer.
- **Build standalone, wire later.** `sprite_rom`, `input_controller`,
  movement, and animation were each fully verified in isolation before being
  connected, which kept every integration step small and reviewable.
- **Reuse over duplication.** `clock_divider`, written in Checkpoint 0 with a
  comment predicting debounce use, ended up instantiated six times.

## Verification approach

- 14 self-checking testbenches, all passing.
- The complete system verified running on a physical Basys3 board - VGA
  output, both sprites, movement, animation, collision, game FSM, score and
  seven-segment display, and the restart flow.
- Exhaustive sweeps where the state space allows it: `sprite_rom` (2048
  addresses), `sprite_renderer` and `pixel_generator` (every pixel x both
  `video_on` states), `collision_detector` (all relative offsets in range).
- Independent reference models rather than mirrored RTL - the circle geometry
  and the hex-to-segment table are each recomputed in the testbench, so a
  transcription error in the RTL's literal tables would be caught, not copied.
- Cross-process timing was measured with scratch probe testbenches instead of
  hand-derived, after an early hand-derivation proved off by one clock.

### Bugs the testbenches actually caught

- `input_controller`: button-to-output cross-wiring from a reversed
  concatenation order (BTNU landed on `reset_request`).
- `clock_divider_tb`: a same-delta race in the testbench's own pulse-width
  check.
- Auto-restart re-collision: the sprite stayed overlapping through a restart
  and would have re-scored every second.

## Known gaps

- **No `sprite_instance_tb`.** It is covered indirectly and thoroughly by
  `sprite_renderer_tb` (including a dedicated per-instance frame-select
  check), but it has no testbench of its own.
- **Checkpoint docs stop at 8.** Checkpoints 9-15 are recorded here and in
  the roadmap rather than as individual `checkpointN.md` files.
- **Hex score display.** Decimal would need a double-dabble BCD converter.

## Natural next steps

- Replace the divide-by-4 `pixel_clock` with an MMCM for exact 25.175 MHz.
- Sprite count is now a copy-paste of one `sprite_instance` + one
  `sprite_controller`; converting to arrays and a generate loop is the
  natural move before a third sprite.
- Register the sprite position into the pixel-clock domain to remove the
  cross-domain read entirely.

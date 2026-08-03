# Checkpoint 6 - Input Controller

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Objective

A reusable module that reads the five Basys3 buttons and produces clean,
debounced, semantic outputs: `move_up`, `move_down`, `move_left`,
`move_right`, `reset_request`. Standalone - not wired into `basys3_top` or
any sprite logic yet. This closes a debt noted back in Checkpoint 0's docs,
which said real debounce logic would arrive at the "button control"
checkpoint; this is that checkpoint.

## Architecture

```
   btnu_i / btnd_i / btnl_i / btnr_i / btnc_i  (raw, async, bouncy)
              |
              v
   input_controller.vhd
   +-------------------------------------------------------+
   |  per button (x5, one generate loop, shared logic):      |
   |    [2-FF synchronizer] -> [stable-count debounce]       |
   |                                                         |
   |  shared: clock_divider -> debounce_tick                 |
   +-------------------------------------------------------+
              |
              v
   move_up / move_down / move_left / move_right / reset_request
```

## Module

### `input_controller` (`src/input_controller.vhd`)

| Port            | Dir | Description                                |
|-----------------|-----|----------------------------------------------|
| `clk_i`         | in  | system clock                                  |
| `rst_i`         | in  | synchronous, active-high                      |
| `btnu_i` .. `btnc_i` | in | raw button inputs, one per Basys3 button |
| `move_up` .. `move_right` | out | '1' while the corresponding button is held (debounced) |
| `reset_request` | out | '1' while BTNC is held (debounced)            |

Generics: `g_DEBOUNCE_TICK_DIV` (default 100,000 - approx. 1 ms at 100 MHz),
`g_DEBOUNCE_STABLE_CNT` (default 3 - consecutive stable ticks required
before a change is accepted).

Outputs are levels, not single-press pulses - the right shape for
continuous movement, which is what these signals exist to eventually drive.

## Design decisions

- **Real debounce, not just synchronization**: a 2-FF synchronizer alone
  (as used for `BTNC` in `basys3_top` since Checkpoint 0, for reset safety)
  is enough to avoid metastability, but not enough to filter mechanical
  switch bounce on press/release. A future movement checkpoint consuming a
  synchronizer-only signal would see spurious multi-toggle noise at every
  press. Debounce here means the synchronized value must stay identical for
  `g_DEBOUNCE_STABLE_CNT` consecutive samples of a slow tick before it's
  accepted.
- **Reused `clock_divider` for the debounce tick**: this module was
  explicitly built in Checkpoint 0 as a generic timing primitive, with its
  own header comment naming "debounce timers" as an intended future use.
  This is that use actually happening, rather than writing a second
  divider/counter that duplicates the same logic.
- **One `generate` loop across 5 buttons, not 5 copy-pasted blocks**: the
  synchronizer and debounce logic is identical per button; a `generate` loop
  keeps it written once. This is also why `input_controller` is easy to
  extend later (adding a 6th button/signal is a generic-and-index change,
  not five more copies of the same process pair).
- **Not integrated into `basys3_top` this checkpoint**: mirrors the
  `sprite_rom` precedent from Checkpoint 3 - built and verified standalone,
  ready for the checkpoint that actually consumes it (sprite movement).

## Rejected alternatives

- **Single-press edge pulses instead of held levels** - rejected; the
  stated future use is continuous movement (a Pong paddle or Snake head
  moving while a button is held), which wants a level, not a one-shot pulse.
  Edge detection can be added on top of a level output later if a menu/UI
  context ever needs it - not the other way around.
- **A dedicated `debouncer` sub-module instantiated 5 times** - considered,
  but the `generate` loop achieves the same "write it once" goal with less
  indirection (no extra entity/port list for a block with no independent
  reuse case outside this module). Revisit if a future checkpoint needs
  debounce logic somewhere `input_controller` doesn't reach.
- **Wiring `input_controller` into `basys3_top` now** - rejected; nothing
  consumes `move_up`/etc. yet, and the requirements explicitly exclude
  movement this checkpoint. Matches the `sprite_rom` precedent.

## Verification

- `tb/input_controller_tb.vhd` (small generics: 4-cycle tick, 3-tick
  stable count) checks:
  1. Reset holds all outputs low regardless of button state.
  2. Each button maps to exactly its own output, no cross-wiring, once held
     long enough to settle.
  3. A just-pressed button does **not** appear on its output before the
     debounce window elapses - proof this is real debounce, not an instant
     passthrough.
  - `PASS: input_controller verified - reset, correct button-to-output mapping, and real debounce delay`

  **A real bug was caught and fixed during this verification**: the initial
  RTL built `raw_buttons` via `btnu_i & btnd_i & btnl_i & btnr_i & btnc_i`,
  which (given `raw_buttons`'s `(4 downto 0)` range) placed `btnu_i` at the
  *highest* index and `btnc_i` at index 0 - the reverse of the `0=up..4=reset`
  mapping the output assignments assumed. Result: `BTNU` was actually wired
  to `reset_request`, `BTND` to `move_right`, `BTNR` to `move_down` (`BTNL`
  happened to land correctly, being the middle bit). The mapping test caught
  all three cross-wirings immediately; fixed by reordering the concatenation
  to `btnc_i & btnr_i & btnl_i & btnd_i & btnu_i`, re-verified clean.

- Full regression: `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`,
  `pixel_generator_tb`, `sprite_rom_tb`, `sprite_controller_tb`,
  `sprite_renderer_tb`, `basys3_top_tb` all still `PASS`.

All nine testbenches run clean, zero assertion failures, via
`xvhdl` -> `xelab` -> `xsim`.

## Vivado project integration

`create_project.tcl` needed no changes (wildcard glob). Verified by deleting
`vivado_project/` entirely and regenerating it from `create_project.tcl`
alone: `input_controller.vhd` appears in the `sources_1` fileset with
`USED_IN_SYNTHESIS = 1` and `USED_IN_SIMULATION = 1`, and
`input_controller_tb.vhd` appears in `sim_1`. No manual "Add Sources" step
required.

## Status

No hardware-visible change - `input_controller` is not yet wired into
`basys3_top`. Nothing to test on hardware this checkpoint.

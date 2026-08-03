# Checkpoint 0 - Project Setup + Full Smoke Test

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Goal

Verify the complete FPGA development workflow, end to end, on the smallest
possible design, and establish the conventions every later checkpoint reuses:

- Project directory structure (`src/`, `tb/`, `constraints/`, `docs/`, `bitstream/`)
- A scripted, reproducible Vivado project (`create_project.tcl`)
- Clocking and synchronous-reset conventions
- A constraints-file convention (single master `.xdc`, uncomment pins per checkpoint)
- Simulation-before-hardware discipline, with a dedicated testbench per module

No VGA logic is included in this checkpoint.

## Architecture

```
                         basys3_top.vhd  (board-specific glue only)
   +----------------------------------------------------------------+
   |                                                                |
   |  CLK100MHZ --+--------------------------------------------+    |
   |              |                                            |    |
   |  BTNC --->[2-FF synchronizer]---> rst --+                 |    |
   |              |                          |                 |    |
   |              |                   +------v-----------+     |    |
   |              +------------------>|   clock_divider   |     |    |
   |                                  | (src/, reusable)  |     |    |
   |                                  | generic: DIV_COUNT|     |    |
   |                                  | clk_i, rst_i       |     |    |
   |                                  |           tick_o---+--+  |    |
   |                                  +-------------------+  |  |    |
   |                                                         v  |    |
   |                                               [toggle_ff]  |    |
   |                                             heartbeat_reg  |    |
   |                                                         |  |    |
   +---------------------------------------------------------+--+----+
                                                               v
                                                     led_heartbeat --> LED0 (pin U16)
```

## Modules

### `clock_divider` (`src/clock_divider.vhd`)

Board-agnostic, generic timing primitive. Counts `g_DIV_COUNT` clock cycles
and emits a single-cycle pulse on `tick_o`. Reused wherever a slow, precise
tick is needed later (debounce timers, animation-frame clocks, etc.)

| Port     | Direction | Width | Description                          |
|----------|-----------|-------|---------------------------------------|
| `clk_i`  | in        | 1     | System clock                          |
| `rst_i`  | in        | 1     | Synchronous, active-high reset        |
| `tick_o` | out       | 1     | One-cycle pulse every `g_DIV_COUNT` cycles |

Generic: `g_DIV_COUNT : positive := 50_000_000`

### `basys3_top` (`src/basys3_top.vhd`)

Board-specific top level. The only module allowed to know about physical
Basys3 pins. Synchronizes the reset button, instantiates `clock_divider`,
and toggles the heartbeat LED once per tick.

| Port            | Direction | Width | Description                    |
|-----------------|-----------|-------|----------------------------------|
| `CLK100MHZ`     | in        | 1     | 100 MHz onboard oscillator (`W5`) |
| `BTNC`          | in        | 1     | Reset button, active-high (`U18`) |
| `led_heartbeat` | out       | 1     | Heartbeat LED, ~1 Hz (`U16`, LED0) |

Generic: `g_HEARTBEAT_DIV : positive := 50_000_000` (simulation overrides this to a small value)

## Simulation results

`tb/clock_divider_tb.vhd` (g_DIV_COUNT = 8, self-checking):
```
Note: PASS: clock_divider verified for 5 periods at g_DIV_COUNT = 8
```

`tb/basys3_top_tb.vhd` (g_HEARTBEAT_DIV = 6, self-checking):
```
Note: PASS: basys3_top verified - reset holds LED low, heartbeat toggles every 6 clock cycles
```

Both run clean with zero assertion failures via `xvhdl` -> `xelab` -> `xsim` (Vivado 2023.1 batch mode).

## Hardware test procedure

See the main [README](../README.md#building-and-running-on-hardware) for full
step-by-step Vivado GUI and programming instructions. Expected result: LED0 on
the Basys3 blinks at approximately 1 Hz. Pressing and holding BTNC forces LED0 off.

## Known considerations

- Vivado warns that the project path (`.../Basys3_Sprite_Engine/vivado_project`)
  exceeds 80 characters, close to the 260-character Windows path limit. Not an
  issue for this checkpoint; worth revisiting if later checkpoints add IP
  cores or Block Designs with deep generated-file paths.

# Basys3_Sprite_Engine

A reusable, modular 2D sprite/graphics engine for the Digilent Basys3
(Artix-7 XC7A35T), built in VHDL with Vivado 2023.1. Intended as a base for
future projects: Pong, Snake, Space Invaders, dashboards, menus, simple games.

Built checkpoint by checkpoint; each checkpoint is simulated before it is
tested on hardware.

## Directory structure

```
Basys3_Sprite_Engine/
├── README.md              this file
├── create_project.tcl     regenerates the Vivado project from source (disposable project dir)
├── .gitignore
├── docs/                  one file per checkpoint: goal, theory, diagrams, sim results
├── src/                   synthesizable VHDL, reusable board-agnostic modules + board-specific top
├── tb/                    one dedicated testbench per hardware module in src/
├── constraints/           master .xdc - uncomment pins as each checkpoint needs them
└── bitstream/             generated .bit files, copied here after a hardware-verified checkpoint
```

## Building the Vivado project

The Vivado project itself is not version-controlled (see `.gitignore`) -
it's regenerated from `src/`, `tb/`, and `constraints/` on demand:

```bash
vivado -mode batch -source create_project.tcl
```

Or, from the Vivado GUI: **Tools -> Run Tcl Script...** and select
`create_project.tcl`. This creates `vivado_project/Basys3_Sprite_Engine.xpr`
targeting part `xc7a35tcpg236-1`, with `basys3_top` as the synthesis top and
`clock_divider_tb` as the default simulation top.

---

## Checkpoint 0 - Project Setup + Full Smoke Test

**Status: hardware-verified (`checkpoint0-stable`).**

**Goal**: verify the complete FPGA development workflow end-to-end (project
setup -> simulation -> synthesis -> implementation -> bitstream -> board
programming) using a minimal design, and establish the project conventions
every later checkpoint builds on. See [docs/checkpoint0.md](docs/checkpoint0.md)
for the full design writeup, block diagram, and module I/O tables.

**Modules**: `clock_divider` (reusable), `basys3_top` (board-specific)

### Simulation procedure

Requires a VHDL simulator; the commands below use Vivado's built-in `xsim`
from the command line, but the Vivado GUI's **Flow Navigator -> Run
Simulation** works identically once the project is created.

Command-line (from the project root):

```bash
mkdir sim_tmp && cd sim_tmp

# Compile
xvhdl --2008 ../src/clock_divider.vhd ../src/basys3_top.vhd ../tb/clock_divider_tb.vhd ../tb/basys3_top_tb.vhd

# Elaborate + run the clock_divider testbench
xelab clock_divider_tb -s clock_divider_tb_sim
xsim clock_divider_tb_sim -runall

# Elaborate + run the basys3_top testbench
xelab basys3_top_tb -s basys3_top_tb_sim
xsim basys3_top_tb_sim -runall
```

Expected output: both report `PASS: ...` with zero `Error:` lines. Full
results are recorded in [docs/checkpoint0.md](docs/checkpoint0.md#simulation-results).

GUI equivalent: open the project, in the Sources pane right-click the
testbench under the `sim_1` fileset -> **Set as Top**, then click **Run
Simulation -> Run Behavioral Simulation** in the Flow Navigator.

### Hardware test procedure

1. Open (or create via `create_project.tcl`) the Vivado project.
2. Confirm `basys3_top` is set as the top module in the `sources_1` fileset
   (this is the design that gets synthesized - not a testbench).
3. Flow Navigator -> **Run Synthesis**, then **Run Implementation**, then
   **Generate Bitstream**. Wait for each to complete without critical warnings
   or errors.
4. Connect the Basys3 board via USB and power it on.
5. Flow Navigator -> **Open Hardware Manager** -> **Open Target** ->
   **Auto Connect**.
6. **Program Device**, select the generated `.bit` file
   (`vivado_project/Basys3_Sprite_Engine.runs/impl_1/basys3_top.bit`), and
   program the device.
7. **Expected result**: LED0 (bottom-left LED on the board) blinks at
   approximately 1 Hz.
8. Press and hold the center button (BTNC): LED0 should turn off and stay off
   while held, then resume blinking on release.
9. Once confirmed, copy the bitstream into the repo for the record:
   ```bash
   cp vivado_project/Basys3_Sprite_Engine.runs/impl_1/basys3_top.bit bitstream/basys3_top_checkpoint0.bit
   ```

### After hardware verification succeeds

Per project policy, once Checkpoint 0 is confirmed working on real hardware:

1. **Commit to Git** (this project isn't a git repo yet - `git init` first).
2. **Tag the checkpoint** (e.g. `git tag checkpoint0-stable`).
3. **Create a full backup copy** of the project directory.

---

## Checkpoint 1 - VGA Infrastructure

**Status: implemented and simulated; hardware pending.**

**Goal**: reusable VGA timing core - `hsync`/`vsync`, pixel coordinates,
`video_on`. No pixel data, no color, no sprites. See
[docs/checkpoint1.md](docs/checkpoint1.md) for full I/O tables and design notes.

**Modules**: `pixel_clock`, `vga_timing` (both reusable); `basys3_top` modified
to instantiate them and drive `Hsync`/`Vsync`.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/pixel_clock.vhd ../src/vga_timing.vhd ../tb/pixel_clock_tb.vhd ../tb/vga_timing_tb.vhd

xelab pixel_clock_tb -s pixel_clock_tb_sim
xsim pixel_clock_tb_sim -runall

xelab vga_timing_tb -s vga_timing_tb_sim
xsim vga_timing_tb_sim -runall
```

Expected: both report `PASS: ...`, zero `Error:` lines. Results recorded in
[docs/checkpoint1.md](docs/checkpoint1.md#simulation-results). GUI equivalent
is the same as Checkpoint 0 (set the testbench as sim top, Run Behavioral Simulation).

### Hardware test procedure

Same flow as Checkpoint 0 (synthesize `basys3_top` -> implement -> generate
bitstream -> program). Connect a VGA monitor/cable to the Basys3's VGA port.

**Expected result**: screen is black (no color output yet), but the monitor
should report a valid, locked signal - typically shown in its on-screen
display as "640x480 @ 60Hz" or similar - rather than "No Signal" / "Out of
Range". That confirms `hsync`/`vsync` timing is correct.

---

## Checkpoint 2 - Sprite ROM (pixel_generator)

**Status: implemented and simulated; hardware pending.**

**Goal**: first visible object - black background, one centered 32x32 white
square, decided only from `pixel_x`/`pixel_y`/`video_on`. No ROM, no
sprites, no animation, no buttons. See [docs/checkpoint2.md](docs/checkpoint2.md)
for full design rationale and rejected alternatives.

**Modules**: `pixel_generator` (new, reusable); `basys3_top` modified to
instantiate it and drive `vgaRed`/`vgaGreen`/`vgaBlue`.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/pixel_generator.vhd ../tb/pixel_generator_tb.vhd
xelab pixel_generator_tb -s pixel_generator_tb_sim
xsim pixel_generator_tb_sim -runall
```

Expected: `PASS: pixel_generator verified exhaustively over 8x6 screen x 2 video_on states ...`,
zero `Error:` lines. Regression: re-run the Checkpoint 0/1 testbenches
(`clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`, `basys3_top_tb`)
against the current sources - all still `PASS`. Full results in
[docs/checkpoint2.md](docs/checkpoint2.md#simulation-results).

### Hardware test procedure

Same flow as Checkpoints 0-1. **Expected result**: black screen with one
centered white 32x32 square.

---

## Checkpoint 3 - Sprite ROM

**Status: implemented and simulated; not yet integrated into rendering (by design).**

**Goal**: reusable ROM holding one 32x32 monochrome sprite bitmap (a filled
circle), addressed only by local sprite coordinates - no screen coordinates,
no rendering, no movement, no animation. See
[docs/checkpoint3.md](docs/checkpoint3.md) for full design rationale and
rejected alternatives.

**Modules**: `sprite_rom` (new, reusable, standalone). `pixel_generator` and
`basys3_top` are unmodified - nothing reads from `sprite_rom` yet.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/sprite_rom.vhd ../tb/sprite_rom_tb.vhd
xelab sprite_rom_tb -s sprite_rom_tb_sim
xsim sprite_rom_tb_sim -runall
```

Expected: `PASS: sprite_rom verified exhaustively over all 32x32 = 1024 addresses`,
zero `Error:` lines. Regression: re-run all Checkpoint 0-2 testbenches
against the current sources - all still `PASS`. Full results in
[docs/checkpoint3.md](docs/checkpoint3.md#verification).

### Vivado project integration

`create_project.tcl` picks up new files under `src/`/`tb/` automatically
(wildcard glob, no explicit file list), so no script changes were needed.
Verified by regenerating `vivado_project/` from scratch and confirming
`sprite_rom.vhd` is in the `sources_1` fileset with synthesis and simulation
both enabled, and `sprite_rom_tb.vhd` is in `sim_1`.

### Hardware test procedure

None yet - `sprite_rom` isn't wired into `basys3_top`, so there's no new
hardware-visible behavior this checkpoint.

---

## Checkpoint 4 - Sprite Renderer

**Status: implemented and simulated; hardware pending.**

**Goal**: replace Checkpoint 2's hardcoded square with a real renderer that
reads pixel data from `sprite_rom` - one static, centered 32x32 sprite, no
movement, no animation, no multiple sprites, no transparency, no scaling.
See [docs/checkpoint4.md](docs/checkpoint4.md) for the full rendering
pipeline, design decisions, and rejected alternatives.

**Modules**: `sprite_renderer` (new, instantiates `sprite_rom`);
`pixel_generator` rewritten as a thin pass-through to it (same external
interface). `basys3_top` and `sprite_rom` unmodified.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/sprite_rom.vhd ../src/sprite_renderer.vhd ../tb/sprite_renderer_tb.vhd
xelab sprite_renderer_tb -s sprite_renderer_tb_sim
xsim sprite_renderer_tb_sim -runall
```

Expected: `PASS: sprite_renderer verified exhaustively over 40x36 screen x 2 video_on states ...`,
zero `Error:` lines. Regression: re-run all Checkpoint 0-3 testbenches
against the current sources (`pixel_generator_tb` was updated to match
`pixel_generator`'s new delegated behavior) - all still `PASS`. Full results
in [docs/checkpoint4.md](docs/checkpoint4.md#verification).

### Vivado project integration

`create_project.tcl` picks up new files automatically (wildcard glob, no
script changes needed). Verified by regenerating `vivado_project/` from
scratch: `sprite_renderer.vhd` is in `sources_1` with synthesis and
simulation both enabled, `sprite_renderer_tb.vhd` is in `sim_1`.

### Hardware test procedure

Same flow as Checkpoints 0-2. **Expected result**: black screen with one
centered white 32x32 filled circle (replacing Checkpoint 2's square).

---

## Checkpoint 5 - Sprite Controller

**Status: implemented and simulated; behaviorally identical to Checkpoint 4 on hardware.**

**Goal**: a reusable module owning the sprite's position (`sprite_x`,
`sprite_y`) and enable state (`sprite_enable`) - static/centered and always
enabled for now, but `sprite_renderer` no longer hardcodes position itself.
Pure architecture change; nothing new to see on screen. See
[docs/checkpoint5.md](docs/checkpoint5.md) for full design rationale and
rejected alternatives.

**Modules**: `sprite_controller` (new); `sprite_renderer` modified (position
generics -> position/enable ports, no longer knows screen size);
`pixel_generator` modified internally (instantiates both, wires them
together) but its external interface is unchanged, so `basys3_top` needed
zero modifications.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/sprite_controller.vhd ../tb/sprite_controller_tb.vhd
xelab sprite_controller_tb -s sprite_controller_tb_sim
xsim sprite_controller_tb_sim -runall
```

Expected: `PASS: sprite_controller verified - centering formula correct for two generic combinations, sprite_enable always '1'`,
zero `Error:` lines. Regression: re-run all Checkpoint 0-4 testbenches
against the current sources (`sprite_renderer_tb` was updated for the new
port interface; `pixel_generator_tb` needed **no changes** at all) - all
still `PASS`. Full results in [docs/checkpoint5.md](docs/checkpoint5.md#verification).

### Vivado project integration

`create_project.tcl` picks up new files automatically (wildcard glob, no
script changes needed). Verified by regenerating `vivado_project/` from
scratch: `sprite_controller.vhd` is in `sources_1` with synthesis and
simulation both enabled, `sprite_controller_tb.vhd` is in `sim_1`.

### Hardware test procedure

Same flow as Checkpoints 0-2. **Expected result**: identical to Checkpoint 4
- black screen, one centered white 32x32 filled circle.

---

## Checkpoint 6 - Input Controller

**Status: implemented and simulated; not wired into hardware yet (no hardware-visible change).**

**Goal**: a reusable module reading the five Basys3 buttons and producing
debounced, semantic outputs (`move_up`, `move_down`, `move_left`,
`move_right`, `reset_request`). Standalone - no sprite movement, no
`basys3_top` changes. See [docs/checkpoint6.md](docs/checkpoint6.md) for
full design rationale, rejected alternatives, and a real wiring bug caught
and fixed during verification.

**Modules**: `input_controller` (new, reuses `clock_divider` for its
debounce tick). `sprite_controller`, `sprite_renderer`, and `basys3_top` are
all unmodified.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/clock_divider.vhd ../src/input_controller.vhd ../tb/input_controller_tb.vhd
xelab input_controller_tb -s input_controller_tb_sim
xsim input_controller_tb_sim -runall
```

Expected: `PASS: input_controller verified - reset, correct button-to-output mapping, and real debounce delay`,
zero `Error:` lines. Regression: re-run all Checkpoint 0-5 testbenches
against the current sources - all still `PASS`. Full results in
[docs/checkpoint6.md](docs/checkpoint6.md#verification).

### Vivado project integration

`create_project.tcl` picks up new files automatically (wildcard glob, no
script changes needed). Verified by regenerating `vivado_project/` from
scratch: `input_controller.vhd` is in `sources_1` with synthesis and
simulation both enabled, `input_controller_tb.vhd` is in `sim_1`.

### Hardware test procedure

None - `input_controller` isn't wired into `basys3_top`, so there's no new
hardware-visible behavior this checkpoint.

---

## Checkpoint 7 - Sprite Movement

**Status: implemented, simulated, and wired to real hardware (approved architecture update, same session) - hardware test pending.**

**Goal**: real, button-driven sprite movement (1px per tick, boundary
clamped, opposite directions cancel, `reset_request` snaps back to center).
First implemented in isolation (movement logic in `sprite_controller.vhd`,
electrically disconnected from real hardware by design); then, after
review and approval, wired through `pixel_generator.vhd`/`basys3_top.vhd`
to the real 100 MHz clock and the five Basys3 buttons. See
[docs/checkpoint7.md](docs/checkpoint7.md) for the full design rationale, a
real cross-process timing subtlety encountered during verification, the
mandatory Architecture Review, and the follow-up wiring update.

**Modules**: `sprite_controller` (movement logic; instantiates
`input_controller` and its own `clock_divider` for movement pacing),
`pixel_generator` (added `clk_i`/`rst_i`/button pass-through ports, each
defaulted so its own testbench needed no changes), `basys3_top` (added
`BTNU`/`BTND`/`BTNL`/`BTNR` ports; wires `CLK100MHZ`, `rst`, and all five
buttons down into `pixel_generator` - `BTNC` now does double duty as both
the board-wide reset and the sprite's `reset_request`). `sprite_renderer`
and `sprite_rom` are unmodified throughout.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/clock_divider.vhd ../src/input_controller.vhd ../src/sprite_controller.vhd ../tb/sprite_controller_tb.vhd
xelab sprite_controller_tb -s sprite_controller_tb_sim
xsim sprite_controller_tb_sim -runall
```

Expected: `PASS: sprite_controller verified - initial position, 1px/tick movement in all 4 directions, boundary clamping, opposite-direction cancellation, diagonal movement, and reset_request override`,
zero `Error:` lines. Regression: re-run all Checkpoint 0-6 testbenches
against the current sources - all still `PASS` both before and after the
wiring update (`pixel_generator_tb` needed **no changes** either time;
`basys3_top_tb` needed a small update after wiring, tying the four new
button ports to `'0'`). Full results in
[docs/checkpoint7.md](docs/checkpoint7.md#verification).

### Vivado project integration

`create_project.tcl` needed no changes (wildcard glob), both for the
original movement implementation and the follow-up wiring. Verified both
times by regenerating `vivado_project/` from scratch: all modified files
(`sprite_controller.vhd`, then `basys3_top.vhd`/`pixel_generator.vhd`) show
`USED_IN_SYNTHESIS = 1` and `USED_IN_SIMULATION = 1` in `sources_1`.

### Hardware test procedure

Same flow as Checkpoints 0-2 (synthesize `basys3_top` -> implement ->
generate bitstream -> program - not run yet as part of this checkpoint).
**Expected result**: centered white circle at power-up/`BTNC`; holding
`BTNU`/`BTND`/`BTNL`/`BTNR` moves it 1px at a time (~10 ms/pixel) in that
direction, clamped to stay fully on screen; opposite-direction pairs held
together produce no movement on that axis; `BTNC` snaps the sprite back to
center and holds it there even if another button is held at the same time.

---

## Checkpoint 8 - Sprite Animation

**Status: implemented and simulated; not yet wired to `pixel_generator` (no hardware-visible change).**

**Goal**: loop the sprite through 2 animation frames automatically, at a
fixed rate, independent of movement. See
[docs/checkpoint8.md](docs/checkpoint8.md) for full detail.

**Modules**: `sprite_rom` (extended to 2 frames, `frame_index` input),
`sprite_renderer` (new `frame_index_i` pass-through), `sprite_controller`
(new `frame_index` output, own `clock_divider` for animation pacing).
`pixel_generator` and `basys3_top` unmodified - same standalone-then-wire
pattern as Checkpoint 7.

### Simulation procedure

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/sprite_rom.vhd ../tb/sprite_rom_tb.vhd
xelab sprite_rom_tb -s sprite_rom_tb_sim
xsim sprite_rom_tb_sim -runall
```

Expected: `PASS: sprite_rom verified exhaustively over both frames x all 32x32 = 2048 addresses`.
Regression: all 9 testbenches `PASS`. Full results in
[docs/checkpoint8.md](docs/checkpoint8.md#verification).

### Vivado project integration

No new files; all three modified files confirmed in `sources_1` with
synthesis and simulation enabled after regenerating `vivado_project/` from
`create_project.tcl` alone.

### Hardware test procedure

None yet - `frame_index` isn't wired to `sprite_renderer` in
`pixel_generator.vhd`.

---

## Roadmap

See [docs/roadmap.md](docs/roadmap.md) for the canonical, up-to-date
checkpoint status table.

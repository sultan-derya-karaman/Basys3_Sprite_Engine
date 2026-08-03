# Basys3_Sprite_Engine

A reusable VHDL sprite/graphics engine for the Digilent Basys3
(Artix-7 XC7A35T), built with Vivado 2023.1.

Starting from a bare LED heartbeat, it grows into a minimal playable game:
a button-driven animated sprite, a fixed obstacle sprite, VGA output,
collision detection, a game state machine, and a score on the seven-segment
display. Every module is written to be reused for Pong, Snake, Space
Invaders, dashboards, or menus.

**Status: complete and hardware-verified (v1.0.0).** The full system - VGA
output, two sprites, movement, animation, collision detection, the game state
machine, the score and seven-segment display, and the restart flow - has been
verified running on a physical Basys3 board, in addition to passing all 14
simulation testbenches.

---

## What it does

| Control | Effect |
|---|---|
| `BTNU` / `BTND` / `BTNL` / `BTNR` | Move sprite 1, one pixel per ~10 ms, clamped to the screen edges. Opposite directions cancel. |
| `BTNC` | Restart: sprite back to center, game state back to PLAYING, score reset to 0. |
| VGA out | 640x480 @ 60 Hz. Black background, two white 32x32 sprites, both animating between two frames every ~0.5 s. |
| `LED0` | ~1 Hz heartbeat (the design is alive). |
| `LED1` | Lit while the two sprites overlap. |
| `LED2` | Lit while the game is in GAME_OVER. |
| 7-segment | Score, in hex. One point per collision. |

**Game flow:** drive sprite 1 into sprite 2 -> score +1, GAME_OVER for about
one second (sprite parked at center), then the game restarts automatically
with the score preserved. `BTNC` restarts immediately and zeroes the score.

---

## Directory structure

```
Basys3_Sprite_Engine/
├── README.md              this file
├── create_project.tcl     regenerates the Vivado project from source
├── .gitignore
├── docs/
│   ├── project_summary.md final architecture summary and retrospective
│   ├── roadmap.md         canonical checkpoint status
│   └── checkpoint0..8.md  per-checkpoint design writeups
├── src/                   15 synthesizable modules
├── tb/                    14 self-checking testbenches
├── constraints/           Basys3_Master.xdc
└── bitstream/             generated .bit files (once hardware-verified)
```

---

## Architecture

```
                                   basys3_top
                    (the only module that knows physical pin names)
   +-----------------------------------------------------------------------+
   |                                                                       |
   |  CLK100MHZ --+-- clock_divider ---------------------------> LED0       |
   |              |                                                        |
   |  BTNC -->[2FF sync]--> rst ----------------------------+               |
   |              |                                         |               |
   |              +-- pixel_clock --> clk_pixel             |               |
   |                        |                               |               |
   |                        +-- vga_timing --> Hsync/Vsync ------> VGA      |
   |                                  |                                     |
   |                          pixel_x/pixel_y/video_on                       |
   |                                  |                                     |
   |                        +---------v-----------------+                   |
   |                        |     pixel_generator       |                   |
   |                        |  (stable color boundary)  |                   |
   |                        |                           |                   |
   |                        |  sprite_manager           |                   |
   |                        |   ├─ sprite_controller x2 |                   |
   |                        |   │   └─ input_controller |                   |
   |                        |   ├─ collision_detector   |                   |
   |                        |   └─ game_fsm             |                   |
   |                        |          |                |                   |
   |                        |  sprite_renderer          |                   |
   |                        |   └─ sprite_instance x2   |                   |
   |                        |        └─ sprite_rom      |                   |
   |                        +---------+-----------------+                   |
   |                                  |                                     |
   |                     RGB ---------+------------------------> VGA        |
   |                     collision ---+------------------------> LED1       |
   |                     game_over ---+--+---------------------> LED2       |
   |                                     |                                  |
   |                                score_counter --> seven_seg_driver --> 7seg
   +-----------------------------------------------------------------------+
```

Module-by-module roles, design principles, and a verification retrospective
are in [docs/project_summary.md](docs/project_summary.md).

---

## Building the Vivado project

The Vivado project is not version-controlled - it is regenerated from
`src/`, `tb/`, and `constraints/`:

```bash
vivado -mode batch -source create_project.tcl
```

Or from the GUI: **Tools -> Run Tcl Script...** -> `create_project.tcl`.
This creates `vivado_project/Basys3_Sprite_Engine.xpr` for part
`xc7a35tcpg236-1`, with `basys3_top` as the synthesis top.

`create_project.tcl` globs `src/*.vhd` and `tb/*.vhd`, so it always picks up
every source file - no manual "Add Sources" step needed.

---

## Simulation

All 14 testbenches are self-checking: each reports a single `PASS:` line and
raises assertion errors on failure.

```bash
mkdir sim_tmp && cd sim_tmp

xvhdl --2008 ../src/*.vhd ../tb/*.vhd
xelab <testbench_name> -s sim_snapshot
xsim sim_snapshot -runall
```

For example, to run the collision detector:

```bash
xelab collision_detector_tb -s cd_sim
xsim cd_sim -runall
```

GUI equivalent: set the testbench as top of the `sim_1` fileset, then
**Run Simulation -> Run Behavioral Simulation**.

Testbenches: `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`,
`sprite_rom_tb`, `input_controller_tb`, `sprite_controller_tb`,
`collision_detector_tb`, `game_fsm_tb`, `sprite_manager_tb`,
`sprite_renderer_tb`, `pixel_generator_tb`, `score_counter_tb`,
`seven_seg_driver_tb`, `basys3_top_tb`.

---

## Building and running on hardware

1. **Regenerate the Vivado project** with `create_project.tcl` (above). It
   globs `src/` and `tb/`, so every source file is picked up automatically -
   no manual "Add Sources" step.
2. **Run synthesis, implementation, and bitstream generation.**
3. **Connect a VGA monitor** to the Basys3's VGA port and power the board
   over USB.
4. **Program the device** via Hardware Manager -> Open Target -> Auto Connect
   -> Program Device.

### Verified hardware behavior

The following has been confirmed on a physical Basys3:

- LED0 blinks at ~1 Hz.
- The monitor locks to 640x480 @ 60 Hz and shows two white circles on black,
  each pulsing between a larger and smaller circle about twice a second.
- Holding a direction button walks the movable sprite around; it stops at the
  screen edges.
- Driving it into the other sprite lights LED1 and LED2, bumps the score on
  the seven-segment display, and parks the sprite at center for about a
  second before play restarts automatically with the score preserved.
- `BTNC` re-centers the sprite, restarts immediately, and clears the score to
  `0000`.

### Troubleshooting

If the screen stays blank, check `Hsync`/`Vsync` first - if the monitor
reports no signal at all, the problem is in the clock/timing path rather than
the sprite path.

---

## Known behavior and limitations

- **Score is displayed in hex** - identical to decimal for 0-9, then A-F.
- **Movement stops ~3 ms after GAME_OVER**, not instantly: the FSM gates the
  buttons, but the gated level still has to clear the debounce window, so a
  few extra pixels of travel land first.
- **Pixel clock is 25.000 MHz, not 25.175 MHz** (divide-by-4 rather than an
  MMCM). A ~0.7% deviation, accepted without issue by the monitor used for
  hardware verification; an MMCM would give the exact rate if a fussier
  display ever refuses to lock.
- **Sprite position crosses clock domains combinationally** (100 MHz ->
  pixel clock). Position changes far slower than a frame, so the worst
  realistic symptom is a rare single-frame tear.

---

## Roadmap and history

- [docs/roadmap.md](docs/roadmap.md) - canonical checkpoint status table.
- [docs/project_summary.md](docs/project_summary.md) - final architecture
  summary, verification approach, bugs caught, and next steps.
- `docs/checkpoint0.md` .. `docs/checkpoint8.md` - detailed design writeups
  for the early checkpoints, including rejected alternatives.

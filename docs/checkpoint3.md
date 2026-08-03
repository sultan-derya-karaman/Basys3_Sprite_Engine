# Checkpoint 3 - Sprite ROM

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Objective

A reusable, standalone ROM holding one 32x32 monochrome sprite bitmap,
addressed only by local sprite coordinates. No rendering, no movement, no
animation, no screen-coordinate awareness - this is pure data plus an
address decoder, nothing else.

## Module

### `sprite_rom` (`src/sprite_rom.vhd`)

| Port             | Dir | Description                          |
|------------------|-----|----------------------------------------|
| `sprite_x_local` | in  | column within the sprite, 0-31         |
| `sprite_y_local` | in  | row within the sprite, 0-31            |
| `sprite_bit`     | out | '1' = sprite pixel set at this address |

No `clk_i`/`rst_i` - purely combinational lookup, no state.

## Architecture

```
   sprite_x_local (0..31) --+
                             |
   sprite_y_local (0..31) --+--> [ sprite_rom ]  --> sprite_bit
```

`sprite_rom` has no port referencing pixel coordinates, `video_on`, or any
VGA signal. It doesn't know it will eventually be read once per visible
screen pixel inside a sprite's bounding box - that translation from screen
space to local sprite space is a future renderer's job, not this module's.
`pixel_generator` was not modified; nothing yet reads from `sprite_rom`.

## Design decisions

- **Bitmap is a filled circle** (radius 16, inscribed in the 32x32 grid) -
  a generic, immediately useful shape (a "ball") rather than an arbitrary
  test pattern, and visually distinct from Checkpoint 2's square so the two
  are easy to tell apart once both exist on screen later.
- **5-bit address inputs** (`unsigned(4 downto 0)`, range 0-31) rather than
  reusing the 10-bit `pixel_x`/`pixel_y` width from `vga_timing` - local
  sprite coordinates only ever need to span the sprite's own size, and using
  the tightest correct width documents that constraint in the port itself.
- **Constant lookup table, `std_logic_vector(0 to 31)` rows** - ascending
  range means bit index equals x directly (no reversal), so the literal ROM
  content reads left-to-right, top-to-bottom exactly as authored - easy to
  proofread against the intended shape.
- **No `clk_i`/`rst_i`** - consistent with the Checkpoint 2 cleanup: a
  module only carries the ports its current implementation needs.

## Rejected alternatives

- **Generic/parameterized sprite size** - rejected for this checkpoint; the
  requirement is one fixed 32x32 sprite, and adding a size generic now would
  be speculative complexity with no current consumer. Reusability here means
  "reusable as a template for other sprite ROMs" (copy the pattern, swap the
  constant), not "one entity generic enough for a
  N x M future" that no other clock cycle uses yet.
- **Bit-reversed (`31 downto 0`) row vectors** - rejected in favor of
  `(0 to 31)` ascending rows specifically so the literal bit pattern in the
  source matches the visual shape without mental reversal.
- **Registered output** - rejected for the same phase-alignment reasoning as
  `pixel_generator`: no clock exists yet to register against, and adding one
  speculatively would be exactly the kind of unused-port cleanup this
  project just did once already.

## Verification

- `tb/sprite_rom_tb.vhd`: exhaustive sweep over all 32x32 = 1024 addresses.
  Expected values are computed independently in the testbench (the same
  integer distance formula used to generate the ROM literal, but evaluated
  fresh at simulation time, not copied from the RTL) - this catches
  transcription errors in the ROM literal itself, not just logic errors in
  how it's read.
  `PASS: sprite_rom verified exhaustively over all 32x32 = 1024 addresses`
- Regression (Checkpoints 0-2 testbenches re-run against current sources):
  `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`, `pixel_generator_tb`,
  `basys3_top_tb` all still `PASS`.

All run clean, zero assertion failures, via `xvhdl` -> `xelab` -> `xsim`.

## Vivado project integration

`create_project.tcl` adds design/simulation sources via
`glob "src/*.vhd"` / `glob "tb/*.vhd"` rather than an explicit file list, so
`sprite_rom.vhd` and `sprite_rom_tb.vhd` are picked up automatically - no
script changes were needed. Verified by deleting `vivado_project/` entirely
and regenerating it from `create_project.tcl` alone (simulating a fresh
clone): `sprite_rom.vhd` appears in the `sources_1` fileset with
`USED_IN_SYNTHESIS = 1` and `USED_IN_SIMULATION = 1`, and `sprite_rom_tb.vhd`
appears in `sim_1`.

## Status

Not yet integrated into rendering or `basys3_top` - by design, per this
checkpoint's scope. Nothing to test on hardware yet.

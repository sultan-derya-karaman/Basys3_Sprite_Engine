# Checkpoint 7 - Sprite Movement

> _Historical record: this documents the project as of this checkpoint. Statuses
> such as "not yet wired" or "not yet tested on hardware" were true at the time
> and were resolved in later checkpoints. For the final state see
> [roadmap.md](roadmap.md) and [project_summary.md](project_summary.md)._

## Objective

Add real, button-driven sprite movement using the existing modular
architecture, modifying only `sprite_controller.vhd`.

## The core design decision

Movement needs a clock and the five raw button signals - neither of which
`sprite_controller` had. Adding them as new ports would normally force
`pixel_generator.vhd` (which instantiates `sprite_controller`) to also
change, to supply them. VHDL resolves this: every new port
(`clk_i`, `rst_i`, `btnu_i`..`btnc_i`) has a **default value**. `pixel_generator.vhd`'s
existing instantiation, using named association, simply doesn't mention
them - they take their defaults. `clk_i` defaults to a constant `'0'`, so in
the current, still-unmodified `pixel_generator`/`basys3_top` hierarchy the
movement logic never runs (no rising edges), and the sprite stays exactly
where it was in Checkpoint 5: centered, static.

This isn't a workaround so much as a continuation of this project's own
established pattern: `sprite_rom` (Checkpoint 3) and `input_controller`
(Checkpoint 6) were both built standalone and fully verified before being
wired into the live rendering path in a later checkpoint. This checkpoint
follows the same shape - `sprite_controller` gains real movement capability
and is thoroughly tested through its own testbench (which drives real
clock/button signals directly, playing the role the eventual top-level
wiring will play), while the actual board-level connection is deliberately
deferred (see Architecture Review below).

## Architecture

```
   sprite_controller.vhd
   +--------------------------------------------------------------+
   |  btnu_i..btnc_i, clk_i, rst_i  (new ports, all defaulted)      |
   |         |                                                     |
   |         v                                                     |
   |   input_controller.vhd  --> move_up/down/left/right,           |
   |   (instantiated inside)      reset_request                    |
   |         |                                                     |
   |         v                                                     |
   |   clock_divider.vhd --> move_tick  (own instance, movement pace)|
   |         |                                                     |
   |         v                                                     |
   |   position register (pos_x, pos_y):                           |
   |     - reset_request or rst_i -> snap to centered start         |
   |     - else on move_tick: +-1 per held direction, clamped        |
   |       to stay inside the screen, opposite pairs cancel          |
   |                                                                |
   |   sprite_x <= pos_x, sprite_y <= pos_y, sprite_enable <= '1'    |
   +--------------------------------------------------------------+
```

## Design decisions

- **Movement paced by its own `move_tick`, not the raw 100 MHz clock**:
  moving 1 pixel per raw clock cycle would sweep the sprite across the
  screen in microseconds - imperceptible. `sprite_controller` instantiates
  its own `clock_divider` (default `g_MOVE_TICK_DIV = 1_000_000`, ~10 ms/pixel
  @ 100 MHz) to pace movement at a visible rate, independent of
  `input_controller`'s own (separate) debounce tick. Two independent
  `clock_divider` instances, no shared state - exactly the kind of reuse the
  module was built for.
- **`g_DEBOUNCE_TICK_DIV`/`g_DEBOUNCE_STABLE_CNT` forwarded as generics**,
  not hardcoded - lets a testbench override them to small values for fast
  simulation (as `input_controller_tb` already did), without touching
  `input_controller.vhd` itself.
- **Opposite-direction cancellation via `if X='1' and Y='0' ... elsif Y='1' and X='0'`**:
  when both are held, neither branch fires - net movement zero for that
  axis. Diagonal movement (e.g. right+down) is unaffected, since the two
  axes are independent if-blocks.
- **`reset_request`/`rst_i` checked unconditionally every cycle, not
  tick-gated**: this means reset takes priority continuously, not just as a
  one-time snap - verified explicitly (Phase 8 below): holding `BTNC` and
  `BTNR` together keeps the sprite pinned at the start position for as long
  as `BTNC` is held, rather than resetting once and then resuming rightward
  movement on the next tick.

## Rejected alternatives

- **Threading `clk_i`/buttons through `pixel_generator.vhd` and
  `basys3_top.vhd` now** - rejected for this checkpoint; explicitly out of
  scope ("modify only `sprite_controller.vhd`"), and consistent with the
  standalone-then-integrate pattern from Checkpoints 3 and 6. See
  Architecture Review.
- **Edge-pulse movement (move 1px per button press) instead of
  held-level/ticked movement** - rejected in Checkpoint 6 already, for the
  same reason: continuous movement while held is what a Pong/Snake-style
  game needs.
- **A single shared `clock_divider` for both debounce and movement pacing**
  - rejected; they're conceptually different rates (debounce needs to be
  fast enough that presses feel responsive, movement needs to be slow
  enough to be visible), and coupling them would make future rate tuning
  awkward. Two cheap, independent instances is simpler.

## Verification

`tb/sprite_controller_tb.vhd` rewritten to cover the new movement behavior
alongside the original static-position check. Uses a small synthetic screen
(10x8 screen, 4x4 sprite -> start (3,2), bounds x in [0,6], y in [0,4]) and
small debounce/move-tick generics for fast, deterministic simulation.

**A timing subtlety worth recording**: getting an *exact* pixel count per
phase (not just "eventually moves") requires knowing precisely when a
held-through-reset button's debounced output first becomes visible, and
when the first `move_tick` after that occurs. Hand-deriving this the first
time gave 180 ns for the first move; the actual value is 190 ns. The 10 ns
gap comes from a **registered signal crossing a process boundary**:
`input_controller`'s debounced output is itself a registered signal driven
by a *different* clocked process than `sprite_controller`'s position
register - a downstream process reading another process's registered
output at the same shared clock always sees that signal's value as of the
edge *before* the producing register's own transition (classic single-cycle
register-to-register latency, the same reason two D-flip-flops on the same
clock don't see each other's simultaneously-changing outputs mid-edge).
Rather than keep re-deriving this by hand, I built a small scratch probe
testbench, empirically measured the exact offset, and used that verified
value in the real testbench - the specific nanosecond figure is a
scheduling artifact, not the actual behavior under test, so pinning it via
simulation is legitimate. The *period* between successive moves (60 ns, one
`move_tick`) was unaffected and matched cleanly.

Eight sequential phases (each with its own fresh reset, so every phase's
timing is independently deterministic):

1. Initial position after reset, no buttons held - center, `sprite_enable='1'`.
2. Hold right: exactly 3 moves to reach `c_MAX_X`, 4th attempt stays clamped.
3. Hold left: exactly 3 moves to reach 0, 4th attempt stays clamped.
4. Hold down: exactly 2 moves to reach `c_MAX_Y`, 3rd attempt stays clamped.
5. Hold up: exactly 2 moves to reach 0, 3rd attempt stays clamped.
6. Hold left+right together: horizontal position never changes.
7. Hold up+down together: vertical position never changes.
8. Hold right+down together (diagonal): both axes move independently,
   y correctly reaches its clamp while x keeps moving.
9. Hold `BTNR`+`BTNC` together: position stays pinned at start the whole
   time, proving `reset_request` continuously overrides movement rather
   than resetting once.

`PASS: sprite_controller verified - initial position, 1px/tick movement in all 4 directions, boundary clamping, opposite-direction cancellation, diagonal movement, and reset_request override`

Full regression: `clock_divider_tb`, `pixel_clock_tb`, `vga_timing_tb`,
`pixel_generator_tb`, `sprite_rom_tb`, `input_controller_tb`,
`sprite_renderer_tb`, `basys3_top_tb` all still `PASS` - notably
`pixel_generator_tb` needed **no changes**, confirming `pixel_generator`'s
interface, and therefore Checkpoint 5's centered-static behavior in the
real integrated hierarchy, is completely unaffected.

All nine testbenches run clean, zero assertion failures, via
`xvhdl` -> `xelab` -> `xsim`.

## Vivado project integration

`create_project.tcl` needed no changes (wildcard glob). Verified by deleting
`vivado_project/` entirely and regenerating it from `create_project.tcl`
alone: all 9 design sources and 9 simulation sources are present,
`sprite_controller.vhd` shows `USED_IN_SYNTHESIS = 1` and
`USED_IN_SIMULATION = 1`. No manual "Add Sources" step required.

## Expected hardware behavior

**Updated after the architecture change below was approved and implemented
(same session).** The sprite is now expected to actually move on real
hardware:

- At power-up / after pressing **BTNC**: the white filled-circle sprite sits
  centered on screen, exactly as in Checkpoints 4-6.
- Holding **BTNU**/**BTND**/**BTNL**/**BTNR** moves the sprite 1 pixel at a
  time, roughly every 10 ms (the default `g_MOVE_TICK_DIV`), in the
  corresponding direction, for as long as the button is held.
- The sprite stops exactly at the screen edge in each direction - it cannot
  move partially off-screen.
- Holding two buttons for the same axis (e.g. **BTNL**+**BTNR** together)
  produces no movement on that axis; holding buttons for different axes
  (e.g. **BTNR**+**BTND**) moves diagonally.
- **BTNC** snaps the sprite back to the centered start position (and also
  still performs the board-wide reset, per `basys3_top`'s existing
  synchronizer) - holding it keeps the sprite pinned at center even if
  another direction button is held at the same time.

The original text below ("no change from Checkpoint 5") described the
state *before* the approved wiring change; kept for the historical record,
see the Architecture Review section immediately following it.

~~No change from Checkpoint 5 - the centered circle, static, exactly as
before. This was intentional: `clk_i`/buttons were left at their default,
unconnected values in the `pixel_generator`/`basys3_top` hierarchy, so the
movement logic never executed. Real on-hardware movement required the
integration step named in the Architecture Review below.~~

## Architecture Review

**Is the architecture still modular and scalable?** Yes. Each module still
has exactly one job (`sprite_rom`: bitmap data; `sprite_renderer`: pixel
decision; `input_controller`: clean button signals; `sprite_controller`:
position/enable, now including movement policy), and the interface boundary
`pixel_generator` presents to `basys3_top` hasn't moved at all across four
checkpoints of internal changes behind it.

**Did this checkpoint introduce any unnecessary coupling?** No new coupling
between modules - `sprite_controller` now depends on `input_controller`,
which is an intentional, direct dependency (not incidental coupling). The
one thing worth naming honestly: the defaulted-port mechanism is a
deliberate, temporary gap, not hidden coupling - `sprite_controller` is
functionally complete but electrically disconnected from the real clock and
buttons in the current hierarchy.

**Would I change the architecture before the next checkpoint?** Yes, one
thing: **wire `clk_i`, `rst`, and the five button signals from
`basys3_top` down through `pixel_generator` into `sprite_controller`**, so
movement actually reaches hardware. Concretely: add `clk_i`/`rst_i`/five
button ports to `pixel_generator.vhd` (forwarded straight through to its
`sprite_controller` instantiation), and in `basys3_top.vhd` connect
`CLK100MHZ`, the existing synchronized `rst`, and the five `BTNx` board
pins (uncommenting them in the constraints file) into `pixel_generator`.
This is a small, mechanical, well-contained change - no rendering or timing
logic involved - but it does touch three files, which is why I'm not doing
it now.

**I am not implementing this. Waiting for your approval before making this
architectural change.**

### Update: approved and implemented (same session)

The wiring change proposed above was approved and carried out exactly as
described:

- `basys3_top.vhd`: added `BTNU`/`BTND`/`BTNL`/`BTNR` ports; wired
  `CLK100MHZ`, the existing synchronized `rst`, and all five buttons into
  `pixel_generator` (`BTNC` now serves double duty - board-wide reset via
  the existing synchronizer, and `sprite_controller`'s `reset_request` via
  `input_controller`'s own debounce).
- `pixel_generator.vhd`: added `clk_i`/`rst_i`/five button ports, each
  still carrying a default value of `'0'` - not because they're expected to
  stay unconnected any more (they now always are, from `basys3_top`), but
  so `pixel_generator_tb.vhd` (which only exercises rendering, not
  movement) didn't need to change.
- `sprite_controller.vhd`: header comment only, updated to reflect that
  it's now genuinely connected rather than electrically isolated. No
  functional or interface change.
- `constraints/Basys3_Master.xdc`: added pin assignments and `set_false_path`
  constraints for `BTNU`/`BTND`/`BTNL`/`BTNR`, matching `BTNC`'s existing
  treatment - required for the design to be synthesizable at all, even
  though synthesis wasn't run as part of this change.

Only `tb/basys3_top_tb.vhd` needed a testbench update (tying the four new
mandatory ports to `'0'`, since its heartbeat test doesn't exercise
movement); every other testbench, including `pixel_generator_tb.vhd`,
needed no changes. Full regression (all 9 testbenches) re-ran clean.
Vivado project integration re-verified the same way as every other
checkpoint: `vivado_project/` deleted and regenerated from
`create_project.tcl` alone, confirming all three modified files remain
correctly enabled for synthesis and simulation with no manual "Add
Sources" step.

This is why the "Expected hardware behavior" section above was updated in
place rather than left as originally written.

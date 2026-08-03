# Roadmap

Canonical checkpoint status for Basys3_Sprite_Engine. `README.md` links here
rather than duplicating this table.

**Project status: complete and released (v1.0.0).** All 15 checkpoints are
implemented, simulation-verified, and confirmed working on a physical
Basys3 board.

| #  | Checkpoint | Status |
|----|---|---|
| 0  | Project Setup + Full Smoke Test | complete |
| 1  | VGA Infrastructure | complete |
| 2  | Pixel Generator (first visible square) | complete |
| 3  | Sprite ROM | complete |
| 4  | Sprite Renderer | complete |
| 5  | Sprite Controller | complete |
| 6  | Input Controller | complete |
| 7  | Sprite Movement (+ approved wiring pass) | complete |
| 8  | Sprite Animation | complete |
| 9  | Sprite Manager | complete |
| 10 | Renderer refactor for multi-sprite (`sprite_instance`) | complete |
| 11 | Second Sprite | complete |
| 12 | Collision Detection | complete |
| 13 | Game FSM (PLAYING / GAME_OVER) | complete |
| 14 | Score + Seven-Segment Display | complete |
| 15 | Release cleanup + documentation | complete |

## Verification status

Two independent layers, both passing:

- **Simulation** - 14 self-checking testbenches (`xvhdl` -> `xelab` -> `xsim`),
  plus clean elaboration of the full `basys3_top` hierarchy.
- **Hardware** - the complete system (VGA output, two sprites, movement,
  animation, collision detection, game FSM, score/seven-segment display, and
  the restart flow) verified running on a Basys3 board. See
  [README.md](../README.md#verified-hardware-behavior) for the observed
  behavior.

## Known behavior and design trade-offs

- **Movement stops ~3 ms after GAME_OVER**, not instantly - the FSM gates the
  buttons, but the gated level still has to clear `input_controller`'s
  debounce window. A few extra pixels of travel land first.
- **Score is displayed in hex.** Identical to decimal for 0-9, then A-F.
- **Sprite 1 is parked at its start position for the whole GAME_OVER second**,
  which is what stops the auto-restart from immediately re-colliding.
- **Cross-domain read of sprite position.** `sprite_x`/`sprite_y` are
  generated in the 100 MHz domain and read combinationally in the pixel-clock
  domain. Position changes far slower than a frame, so the worst realistic
  symptom is a rare single-frame tear if a move lands mid-frame.

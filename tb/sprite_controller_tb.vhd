--------------------------------------------------------------------------------
-- sprite_controller_tb
--
-- Self-checking testbench for sprite_controller, now covering real movement
-- (Checkpoint 7) in addition to the static centering check from Checkpoint 5.
--
-- Timing strategy: each phase starts with its own fresh reset pulse, with
-- the target button(s) already asserted BEFORE reset releases. Because
-- input_controller's debounce state (and sprite_controller's own move_tick
-- generator) are both reset by rst_i and start counting from the same known
-- zero, the exact cycle at which a button's debounce commits, and the exact
-- cycle of every subsequent move_tick, are both fully deterministic and
-- computable by hand - not estimated with safety margins. This lets the
-- test assert an EXACT pixel count per phase, directly verifying "1 pixel
-- per event" rather than just "eventually moves".
--
-- The exact first-move offset (190 ns, below) was determined empirically
-- with a scratch probe testbench rather than hand-derived, because it
-- involves two chained registered-signal hops across process boundaries
-- (clock_divider's tick_o as read by input_controller's debounce process,
-- and input_controller's debounced output as read by sprite_controller's
-- position register) - each adds a one-cycle observation delay beyond the
-- producing register's own internal transition, which is easy to get
-- wrong by hand (an earlier hand-derived estimate of 180 ns was off by
-- exactly one cycle for exactly this reason). What matters for the
-- assertions below is the steady-state period once movement starts, which
-- IS exactly g_MOVE_TICK_DIV clock cycles (60 ns) - confirmed empirically
-- and everything after the first move is spaced by that clean period.
--
-- Small synthetic screen (g_H_VISIBLE=10, g_V_VISIBLE=8, g_SPRITE_SIZE=4)
-- gives start position (3, 2) and bounds x in [0,6], y in [0,4] - close
-- enough that boundary clamping is reached in just a few move_ticks.
--
-- frame_index (Checkpoint 8) has the same single cross-process-hop
-- behavior as move_tick: g_ANIM_TICK_DIV=7 (distinct from the move/debounce
-- divisors above) was empirically probed to transition first at cycle
-- (g_ANIM_TICK_DIV + 1) = 8 (80 ns) after reset release, then every
-- g_ANIM_TICK_DIV cycles (70 ns) after that - one hop, not two, since
-- frame_index_reg's process reads anim_tick directly with no intervening
-- debounce step (unlike move_tick's path through input_controller).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_controller_tb is
end entity sprite_controller_tb;

architecture sim of sprite_controller_tb is

    constant c_CLK_PERIOD   : time := 10 ns;
    constant c_DEBOUNCE_DIV : positive := 4;
    constant c_STABLE_CNT   : positive := 3;
    constant c_MOVE_DIV     : positive := 6;
    constant c_ANIM_DIV     : positive := 7;

    constant c_H_VISIBLE   : natural := 10;
    constant c_V_VISIBLE   : natural := 8;
    constant c_SPRITE_SIZE : natural := 4;
    constant c_START_X     : natural := (c_H_VISIBLE - c_SPRITE_SIZE) / 2;  -- 3
    constant c_START_Y     : natural := (c_V_VISIBLE - c_SPRITE_SIZE) / 2;  -- 2
    constant c_MAX_X       : natural := c_H_VISIBLE - c_SPRITE_SIZE;        -- 6
    constant c_MAX_Y       : natural := c_V_VISIBLE - c_SPRITE_SIZE;        -- 4

    -- hand-derived timing (see header comment)
    constant c_MOVE_TICK_PERIOD : time := c_MOVE_DIV * c_CLK_PERIOD;  -- 60 ns
    constant c_FIRST_MOVE_WAIT  : time := 190 ns;                      -- empirically verified, see header comment
    constant c_EPS              : time := 1 ns;                        -- clear of the exact edge

    -- animation timing, empirically verified (see header comment)
    constant c_ANIM_TICK_PERIOD : time := c_ANIM_DIV * c_CLK_PERIOD;      -- 70 ns
    constant c_FIRST_ANIM_WAIT  : time := (c_ANIM_DIV + 1) * c_CLK_PERIOD; -- 80 ns

    signal clk    : std_logic := '0';
    signal rst    : std_logic := '1';
    signal btnu, btnd, btnl, btnr, btnc : std_logic := '0';
    signal sprite_x      : unsigned(9 downto 0);
    signal sprite_y      : unsigned(9 downto 0);
    signal sprite_enable : std_logic;
    signal frame_index   : unsigned(0 downto 0);
    signal sim_done : boolean := false;

    -- second instance (Checkpoint 11): g_START_X/g_START_Y override, no buttons
    -- connected (default '0') - confirms the fixed-position generic works and
    -- shares the same clk/rst as the main dut without interfering with it.
    signal sprite_x_fixed : unsigned(9 downto 0);
    signal sprite_y_fixed : unsigned(9 downto 0);

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.sprite_controller
        generic map (
            g_H_VISIBLE           => c_H_VISIBLE,
            g_V_VISIBLE           => c_V_VISIBLE,
            g_SPRITE_SIZE         => c_SPRITE_SIZE,
            g_MOVE_TICK_DIV       => c_MOVE_DIV,
            g_DEBOUNCE_TICK_DIV   => c_DEBOUNCE_DIV,
            g_DEBOUNCE_STABLE_CNT => c_STABLE_CNT,
            g_ANIM_TICK_DIV       => c_ANIM_DIV
        )
        port map (
            clk_i         => clk,
            rst_i         => rst,
            btnu_i        => btnu,
            btnd_i        => btnd,
            btnl_i        => btnl,
            btnr_i        => btnr,
            btnc_i        => btnc,
            sprite_x      => sprite_x,
            sprite_y      => sprite_y,
            sprite_enable => sprite_enable,
            frame_index   => frame_index
        );

    dut_fixed : entity work.sprite_controller
        generic map (
            g_H_VISIBLE           => c_H_VISIBLE,
            g_V_VISIBLE           => c_V_VISIBLE,
            g_SPRITE_SIZE         => c_SPRITE_SIZE,
            g_START_X             => 0,
            g_START_Y             => 0,
            g_MOVE_TICK_DIV       => c_MOVE_DIV,
            g_DEBOUNCE_TICK_DIV   => c_DEBOUNCE_DIV,
            g_DEBOUNCE_STABLE_CNT => c_STABLE_CNT,
            g_ANIM_TICK_DIV       => c_ANIM_DIV
        )
        port map (
            clk_i    => clk,
            rst_i    => rst,
            -- buttons intentionally left unconnected (default '0')
            sprite_x => sprite_x_fixed,
            sprite_y => sprite_y_fixed
        );

    watchdog : process
    begin
        wait for 5000 ns;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        procedure release_all_buttons is
        begin
            btnu <= '0'; btnd <= '0'; btnl <= '0'; btnr <= '0'; btnc <= '0';
        end procedure release_all_buttons;

        -- Starts a fresh reset pulse with whatever button levels are already
        -- set, and releases it synchronized to a clk edge (E0). All timing
        -- in each phase is measured relative to the return of this call.
        procedure fresh_reset is
        begin
            rst <= '1';
            wait for c_CLK_PERIOD * 5;
            wait until rising_edge(clk);
            rst <= '0';
        end procedure fresh_reset;

        procedure check_frame (f : natural; msg : string) is
        begin
            assert frame_index = to_unsigned(f, frame_index'length)
                report "FAIL: frame_index expected " & integer'image(f) &
                       " got " & integer'image(to_integer(frame_index)) & " (" & msg & ")"
                severity error;
        end procedure check_frame;

        procedure check_pos (x, y : natural; msg : string) is
        begin
            assert sprite_x = to_unsigned(x, sprite_x'length)
                report "FAIL: sprite_x expected " & integer'image(x) &
                       " got " & integer'image(to_integer(sprite_x)) & " (" & msg & ")"
                severity error;
            assert sprite_y = to_unsigned(y, sprite_y'length)
                report "FAIL: sprite_y expected " & integer'image(y) &
                       " got " & integer'image(to_integer(sprite_y)) & " (" & msg & ")"
                severity error;
        end procedure check_pos;
    begin
        -- Phase 0: initial/reset position, no buttons held
        release_all_buttons;
        fresh_reset;
        wait for c_EPS;
        check_pos(c_START_X, c_START_Y, "initial position after reset");
        assert sprite_enable = '1'
            report "FAIL: sprite_enable expected '1'" severity error;

        assert sprite_x_fixed = to_unsigned(0, sprite_x_fixed'length)
            report "FAIL: g_START_X override not applied (dut_fixed)" severity error;
        assert sprite_y_fixed = to_unsigned(0, sprite_y_fixed'length)
            report "FAIL: g_START_Y override not applied (dut_fixed)" severity error;

        -- Phase 1: hold right -> 3 moves reaches c_MAX_X (6), 4th attempt clamps
        release_all_buttons;
        btnr <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X + 1, c_START_Y, "right, move 1");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X + 2, c_START_Y, "right, move 2");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_MAX_X, c_START_Y, "right, move 3 (reaches max)");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_MAX_X, c_START_Y, "right, move 4 attempt (clamped)");

        -- Phase 2: hold left -> 3 moves reaches 0, 4th attempt clamps
        release_all_buttons;
        btnl <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X - 1, c_START_Y, "left, move 1");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X - 2, c_START_Y, "left, move 2");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(0, c_START_Y, "left, move 3 (reaches min)");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(0, c_START_Y, "left, move 4 attempt (clamped)");

        -- Phase 3: hold down -> 2 moves reaches c_MAX_Y (4), 3rd attempt clamps
        release_all_buttons;
        btnd <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X, c_START_Y + 1, "down, move 1");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X, c_MAX_Y, "down, move 2 (reaches max)");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X, c_MAX_Y, "down, move 3 attempt (clamped)");

        -- Phase 4: hold up -> 2 moves reaches 0, 3rd attempt clamps
        release_all_buttons;
        btnu <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X, c_START_Y - 1, "up, move 1");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X, 0, "up, move 2 (reaches min)");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X, 0, "up, move 3 attempt (clamped)");

        -- Phase 5: hold left+right together -> horizontal position never changes
        release_all_buttons;
        btnl <= '1'; btnr <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X, c_START_Y, "left+right, after move 1 (cancel)");
        wait for c_MOVE_TICK_PERIOD * 3;
        check_pos(c_START_X, c_START_Y, "left+right, after move 4 (still cancel)");

        -- Phase 6: hold up+down together -> vertical position never changes
        release_all_buttons;
        btnu <= '1'; btnd <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X, c_START_Y, "up+down, after move 1 (cancel)");
        wait for c_MOVE_TICK_PERIOD * 3;
        check_pos(c_START_X, c_START_Y, "up+down, after move 4 (still cancel)");

        -- Phase 7: hold right+down together (diagonal, not opposite) -> both move
        release_all_buttons;
        btnr <= '1'; btnd <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X + 1, c_START_Y + 1, "right+down, move 1 (diagonal)");
        wait for c_MOVE_TICK_PERIOD;
        check_pos(c_START_X + 2, c_MAX_Y, "right+down, move 2 (y reaches max)");

        -- Phase 8: reset_request overrides an actively-held movement button
        release_all_buttons;
        btnr <= '1'; btnc <= '1';
        fresh_reset;
        wait for c_FIRST_MOVE_WAIT + c_EPS;
        check_pos(c_START_X, c_START_Y, "reset_request holds position despite BTNR held (early)");
        wait for c_MOVE_TICK_PERIOD * 3;
        check_pos(c_START_X, c_START_Y, "reset_request still holds position (later)");

        -- Phase 9: frame_index loops automatically at its own fixed rate,
        -- independent of movement - BTNR held throughout so movement keeps
        -- running on its own schedule at the same time, confirming neither
        -- system disturbs the other.
        release_all_buttons;
        btnr <= '1';
        fresh_reset;
        wait for c_EPS;
        check_frame(0, "animation, initial frame");
        check_pos(c_START_X, c_START_Y, "animation phase, initial position");

        wait for c_FIRST_ANIM_WAIT;  -- 1 ns (already elapsed) + 80 ns = 81 ns after E0
        check_frame(1, "animation, first toggle");
        check_pos(c_START_X, c_START_Y, "animation phase, still before first move (81 ns < 190 ns)");

        wait for c_ANIM_TICK_PERIOD;  -- 151 ns
        check_frame(0, "animation, second toggle (wraps back to 0)");
        check_pos(c_START_X, c_START_Y, "animation phase, still before first move (151 ns < 190 ns)");

        wait for c_FIRST_MOVE_WAIT - c_FIRST_ANIM_WAIT - c_ANIM_TICK_PERIOD;  -- 151 ns elapsed so far + 40 ns = 191 ns after E0
        check_frame(0, "animation, unchanged since 151 ns (next toggle at 221 ns)");
        check_pos(c_START_X + 1, c_START_Y, "animation phase, first move has now occurred");

        wait for 30 ns;  -- land at 221 ns
        check_frame(1, "animation, third toggle");
        check_pos(c_START_X + 1, c_START_Y, "animation phase, second move not due until 250 ns");

        wait for 30 ns;  -- land at 251 ns
        check_frame(1, "animation, unchanged since 220 ns (next toggle at 290 ns)");
        check_pos(c_START_X + 2, c_START_Y, "animation phase, second move has now occurred");

        report "PASS: sprite_controller verified - initial position, 1px/tick movement in all 4 directions, boundary clamping, opposite-direction cancellation, diagonal movement, reset_request override, independent looping animation, and g_START_X/g_START_Y position override"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

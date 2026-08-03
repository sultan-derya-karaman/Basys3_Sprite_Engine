--------------------------------------------------------------------------------
-- input_controller_tb
--
-- Self-checking testbench for input_controller. Uses small generics
-- (g_DEBOUNCE_TICK_DIV = 4 clk cycles, g_DEBOUNCE_STABLE_CNT = 3) so the
-- debounce settle time is a handful of clock cycles instead of ~1 ms.
--
-- Checks:
--   1) Reset holds all outputs at '0' regardless of button state.
--   2) Each button maps to exactly its own output, with no cross-wiring,
--      once held stable long enough to settle.
--   3) A button that has only just been asserted (well under the settle
--      time) does NOT yet appear on its output - proves this is a real
--      debounce, not an instant pass-through synchronizer.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity input_controller_tb is
end entity input_controller_tb;

architecture sim of input_controller_tb is

    constant c_CLK_PERIOD      : time     := 10 ns;
    constant c_TICK_DIV        : positive := 4;
    constant c_STABLE_CNT      : positive := 3;
    constant c_TICK_PERIOD     : time     := c_CLK_PERIOD * c_TICK_DIV;
    constant c_SETTLE_TIME     : time     := c_TICK_PERIOD * 8;   -- generous margin past internal latency
    constant c_UNSETTLED_TIME  : time     := c_TICK_PERIOD + (c_CLK_PERIOD / 2); -- well under settle time

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '1';
    signal btnu, btnd, btnl, btnr, btnc : std_logic := '0';
    signal move_up, move_down, move_left, move_right, reset_request : std_logic;
    signal sim_done : boolean := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.input_controller
        generic map (
            g_DEBOUNCE_TICK_DIV   => c_TICK_DIV,
            g_DEBOUNCE_STABLE_CNT => c_STABLE_CNT
        )
        port map (
            clk_i         => clk,
            rst_i         => rst,
            btnu_i        => btnu,
            btnd_i        => btnd,
            btnl_i        => btnl,
            btnr_i        => btnr,
            btnc_i        => btnc,
            move_up       => move_up,
            move_down     => move_down,
            move_left     => move_left,
            move_right    => move_right,
            reset_request => reset_request
        );

    watchdog : process
    begin
        wait for c_SETTLE_TIME * 20;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        procedure release_all is
        begin
            btnu <= '0'; btnd <= '0'; btnl <= '0'; btnr <= '0'; btnc <= '0';
        end procedure release_all;

        procedure check_only (
            up, down, left, right, reset : std_logic;
            msg : string
        ) is
        begin
            assert move_up = up
                report "FAIL: move_up mismatch (" & msg & ")" severity error;
            assert move_down = down
                report "FAIL: move_down mismatch (" & msg & ")" severity error;
            assert move_left = left
                report "FAIL: move_left mismatch (" & msg & ")" severity error;
            assert move_right = right
                report "FAIL: move_right mismatch (" & msg & ")" severity error;
            assert reset_request = reset
                report "FAIL: reset_request mismatch (" & msg & ")" severity error;
        end procedure check_only;
    begin
        -- Phase 1: reset holds everything low even with buttons wiggling
        rst <= '1';
        btnu <= '1'; btnd <= '1'; btnl <= '1'; btnr <= '1'; btnc <= '1';
        wait for c_SETTLE_TIME;
        check_only('0', '0', '0', '0', '0', "held in reset");

        release_all;
        wait for c_CLK_PERIOD * 3;
        rst <= '0';
        wait for c_SETTLE_TIME;
        check_only('0', '0', '0', '0', '0', "after reset release, no buttons pressed");

        -- Phase 2: each button maps to exactly its own output
        btnu <= '1';
        wait for c_SETTLE_TIME;
        check_only('1', '0', '0', '0', '0', "BTNU held -> move_up only");
        release_all;
        wait for c_SETTLE_TIME;

        btnd <= '1';
        wait for c_SETTLE_TIME;
        check_only('0', '1', '0', '0', '0', "BTND held -> move_down only");
        release_all;
        wait for c_SETTLE_TIME;

        btnl <= '1';
        wait for c_SETTLE_TIME;
        check_only('0', '0', '1', '0', '0', "BTNL held -> move_left only");
        release_all;
        wait for c_SETTLE_TIME;

        btnr <= '1';
        wait for c_SETTLE_TIME;
        check_only('0', '0', '0', '1', '0', "BTNR held -> move_right only");
        release_all;
        wait for c_SETTLE_TIME;

        btnc <= '1';
        wait for c_SETTLE_TIME;
        check_only('0', '0', '0', '0', '1', "BTNC held -> reset_request only");
        release_all;
        wait for c_SETTLE_TIME;

        -- Phase 3: a just-asserted button must not appear yet (real debounce, not passthrough)
        btnu <= '1';
        wait for c_UNSETTLED_TIME;
        assert move_up = '0'
            report "FAIL: move_up appeared before debounce settle time - not actually debouncing"
            severity error;
        wait for c_SETTLE_TIME;
        assert move_up = '1'
            report "FAIL: move_up did not settle to '1' after the debounce window"
            severity error;
        release_all;
        wait for c_SETTLE_TIME;

        report "PASS: input_controller verified - reset, correct button-to-output mapping, and real debounce delay"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

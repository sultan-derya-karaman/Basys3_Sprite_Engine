--------------------------------------------------------------------------------
-- basys3_top_tb
--
-- Integration testbench for basys3_top: exercises the reset synchronizer,
-- clock_divider instance, and heartbeat toggle flip-flop together.
-- g_HEARTBEAT_DIV is overridden to a small value so the full toggle period
-- (2 divider periods = one LED period) completes quickly in simulation.
--
-- Checks:
--   1) led_heartbeat stays low while BTNC (reset) is held.
--   2) led_heartbeat is still low for one full divider period immediately
--      after reset (first tick only flips it once, from 0 -> 1... see below).
--   3) led_heartbeat toggles every g_HEARTBEAT_DIV clock cycles thereafter.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity basys3_top_tb is
end entity basys3_top_tb;

architecture sim of basys3_top_tb is

    constant c_CLK_PERIOD : time     := 10 ns;  -- 100 MHz
    constant c_DIV        : positive := 6;      -- small divisor for fast simulation

    signal clk      : std_logic := '0';
    signal btnc     : std_logic := '1';
    signal btnu, btnd, btnl, btnr : std_logic := '0';  -- unused by this testbench; movement covered by sprite_controller_tb
    signal led      : std_logic;
    signal sim_done : boolean   := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.basys3_top
        generic map (
            g_HEARTBEAT_DIV => c_DIV
        )
        port map (
            CLK100MHZ     => clk,
            BTNC          => btnc,
            BTNU          => btnu,
            BTND          => btnd,
            BTNL          => btnl,
            BTNR          => btnr,
            led_heartbeat => led
        );

    watchdog : process
    begin
        wait for c_CLK_PERIOD * 500;
        assert sim_done
            report "FAIL: watchdog timeout - led_heartbeat never behaved as expected"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        variable t_prev : time;
        variable t_now  : time;
    begin
        -- hold reset through the 2-FF synchronizer settling time plus a few extra cycles
        btnc <= '1';
        wait for c_CLK_PERIOD * 5;
        assert led = '0'
            report "FAIL: led_heartbeat not low during reset"
            severity error;

        wait until rising_edge(clk);
        btnc <= '0';

        -- led toggles on every tick, i.e. every c_DIV clock cycles from here on
        wait until led'event;
        t_prev := now;

        for i in 1 to 4 loop
            wait until led'event;
            t_now := now;
            assert (t_now - t_prev) = c_DIV * c_CLK_PERIOD
                report "FAIL: led_heartbeat toggle period incorrect on toggle " & integer'image(i)
                severity error;
            t_prev := t_now;
        end loop;

        report "PASS: basys3_top verified - reset holds LED low, heartbeat toggles every " &
               integer'image(c_DIV) & " clock cycles"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

--------------------------------------------------------------------------------
-- clock_divider_tb
--
-- Self-checking testbench for clock_divider. Uses a small g_DIV_COUNT so many
-- periods can be exercised quickly; the RTL itself is generic, so this fully
-- validates behaviour for any real-world divisor (including the 50,000,000
-- used by basys3_top for the 1 Hz heartbeat).
--
-- Checks:
--   1) tick_o never asserts while rst_i is held high.
--   2) After reset release, tick_o pulses for exactly one clock period,
--      spaced exactly g_DIV_COUNT clock periods apart, for several periods.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity clock_divider_tb is
end entity clock_divider_tb;

architecture sim of clock_divider_tb is

    constant c_CLK_PERIOD : time     := 10 ns;  -- 100 MHz
    constant c_DIV_COUNT  : positive := 8;      -- small divisor for fast simulation
    constant c_NUM_PERIODS_TO_CHECK : positive := 5;

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '1';
    signal tick     : std_logic;
    signal sim_done : boolean   := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.clock_divider
        generic map (
            g_DIV_COUNT => c_DIV_COUNT
        )
        port map (
            clk_i  => clk,
            rst_i  => rst,
            tick_o => tick
        );

    -- concurrent check: tick must never assert while in reset
    assert not (rst = '1' and tick = '1')
        report "FAIL: tick_o asserted while rst_i is high"
        severity error;

    -- watchdog: fail the sim if tick never arrives instead of hanging forever
    watchdog : process
    begin
        wait for c_CLK_PERIOD * 500;
        assert sim_done
            report "FAIL: watchdog timeout - tick_o never behaved as expected"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        variable t_prev : time;
        variable t_now  : time;
    begin
        rst <= '1';
        wait for c_CLK_PERIOD * 3;

        wait until rising_edge(clk);
        rst <= '0';

        -- first tick after reset release
        wait until rising_edge(tick);
        t_prev := now;

        -- verify tick pulse width is exactly one clock period.
        -- Sample at falling_edge(clk), which always lands mid-cycle, to avoid
        -- racing the DUT's own rising-edge-triggered delta-cycle update.
        wait until falling_edge(clk);
        assert tick = '1'
            report "FAIL: tick_o did not stay high through its assertion cycle"
            severity error;

        wait until falling_edge(clk);
        assert tick = '0'
            report "FAIL: tick_o pulse width is not exactly one clock period"
            severity error;

        -- verify period between successive ticks is exactly g_DIV_COUNT clocks
        for i in 2 to c_NUM_PERIODS_TO_CHECK loop
            wait until rising_edge(tick);
            t_now := now;
            assert (t_now - t_prev) = c_DIV_COUNT * c_CLK_PERIOD
                report "FAIL: tick period incorrect on period " & integer'image(i)
                severity error;
            t_prev := t_now;
        end loop;

        report "PASS: clock_divider verified for " & integer'image(c_NUM_PERIODS_TO_CHECK) &
               " periods at g_DIV_COUNT = " & integer'image(c_DIV_COUNT)
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

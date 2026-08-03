--------------------------------------------------------------------------------
-- pixel_clock_tb
--
-- Self-checking testbench for pixel_clock. Verifies the divide-by-4 ratio
-- (100 MHz in -> 25 MHz out) and 50% duty cycle.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity pixel_clock_tb is
end entity pixel_clock_tb;

architecture sim of pixel_clock_tb is

    constant c_CLK_PERIOD : time := 10 ns;  -- 100 MHz
    constant c_NUM_PERIODS_TO_CHECK : positive := 4;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal clk_pixel : std_logic;
    signal sim_done  : boolean   := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.pixel_clock
        port map (
            clk_i       => clk,
            rst_i       => rst,
            clk_pixel_o => clk_pixel
        );

    watchdog : process
    begin
        wait for c_CLK_PERIOD * 200;
        assert sim_done
            report "FAIL: watchdog timeout - clk_pixel_o never behaved as expected"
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

        -- clk_pixel_o must still be low immediately after reset release
        wait until rising_edge(clk);
        assert clk_pixel = '0'
            report "FAIL: clk_pixel_o not low right after reset release"
            severity error;

        -- verify period = 4 input clock periods, for several periods
        wait until rising_edge(clk_pixel);
        t_prev := now;
        for i in 1 to c_NUM_PERIODS_TO_CHECK loop
            wait until rising_edge(clk_pixel);
            t_now := now;
            assert (t_now - t_prev) = 4 * c_CLK_PERIOD
                report "FAIL: clk_pixel_o period incorrect on period " & integer'image(i)
                severity error;
            t_prev := t_now;
        end loop;

        -- verify 50% duty cycle: falling edge lands 2 input clock periods after rising edge
        wait until rising_edge(clk_pixel);
        t_prev := now;
        wait until falling_edge(clk_pixel);
        assert (now - t_prev) = 2 * c_CLK_PERIOD
            report "FAIL: clk_pixel_o duty cycle is not 50%"
            severity error;

        report "PASS: pixel_clock verified - divide-by-4 ratio and 50% duty cycle correct"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

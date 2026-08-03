--------------------------------------------------------------------------------
-- score_counter_tb
--
-- Self-checking testbench for score_counter. Checks that a sustained
-- (level) event scores exactly one point rather than one per clock, that
-- successive events accumulate, that clear_i and rst_i zero the score, and
-- that releasing reset while event_i is still high does not fabricate a
-- phantom point. A narrow g_SCORE_WIDTH is used so saturation is reachable
-- in a short simulation.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity score_counter_tb is
end entity score_counter_tb;

architecture sim of score_counter_tb is

    constant c_CLK_PERIOD : time     := 10 ns;
    constant c_WIDTH      : positive := 3;   -- saturates at 7

    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal event_s : std_logic := '0';
    signal clear_s : std_logic := '0';
    signal score   : unsigned(c_WIDTH - 1 downto 0);
    signal sim_done : boolean := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.score_counter
        generic map (
            g_SCORE_WIDTH => c_WIDTH
        )
        port map (
            clk_i   => clk,
            rst_i   => rst,
            event_i => event_s,
            clear_i => clear_s,
            score_o => score
        );

    watchdog : process
    begin
        wait for 3000 ns;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        procedure step is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure step;

        procedure check_score (expected : natural; msg : string) is
        begin
            assert score = to_unsigned(expected, score'length)
                report "FAIL: score expected " & integer'image(expected) &
                       " got " & integer'image(to_integer(score)) & " (" & msg & ")"
                severity error;
        end procedure check_score;

        procedure pulse_event is
        begin
            event_s <= '1';
            step;
            step;
            event_s <= '0';
            step;
        end procedure pulse_event;
    begin
        rst <= '1';
        step;
        check_score(0, "zero after reset");

        rst <= '0';
        step;
        check_score(0, "still zero, no events yet");

        -- A sustained (level) event must score exactly ONE point, not one per clock
        event_s <= '1';
        for i in 1 to 10 loop
            step;
        end loop;
        check_score(1, "level held high for 10 clocks scores exactly 1");

        event_s <= '0';
        step;
        check_score(1, "score unchanged when event de-asserts");

        -- Successive events accumulate
        pulse_event;
        check_score(2, "second event");
        pulse_event;
        check_score(3, "third event");

        -- clear_i zeroes the score
        clear_s <= '1';
        step;
        clear_s <= '0';
        step;
        check_score(0, "clear_i zeroed the score");

        -- Counting resumes normally after a clear
        pulse_event;
        check_score(1, "counting resumes after clear");

        -- rst_i zeroes the score too
        rst <= '1';
        step;
        rst <= '0';
        step;
        check_score(0, "rst_i zeroed the score");

        -- Reset released while event_i is HIGH must not fabricate a point
        event_s <= '1';
        step;
        step;
        check_score(1, "one point for this event");
        rst <= '1';            -- reset while the event is still asserted
        step;
        check_score(0, "cleared by rst_i while event still high");
        rst <= '0';
        step;
        step;
        check_score(0, "no phantom point when reset releases with event_i still high");
        event_s <= '0';
        step;

        -- Saturation: drive past the maximum and confirm it sticks, never wraps
        for i in 1 to 12 loop
            pulse_event;
        end loop;
        check_score(7, "saturated at all-ones, did not wrap to 0");

        report "PASS: score_counter verified - one point per event edge (not per clock), accumulation, clear_i/rst_i zeroing, no phantom point on reset release, and saturation without wrap"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

--------------------------------------------------------------------------------
-- game_fsm_tb
--
-- Self-checking testbench for game_fsm. Walks the full state graph:
-- reset -> PLAYING, collision -> GAME_OVER, latching (collision going away
-- must NOT self-clear), restart -> PLAYING, restart ignored while already
-- PLAYING, and rst_i forcing PLAYING out of GAME_OVER.
--
-- All checks are made one delta past a clock edge, so they observe the
-- state register's value after that edge has been processed.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity game_fsm_tb is
end entity game_fsm_tb;

architecture sim of game_fsm_tb is

    constant c_CLK_PERIOD : time := 10 ns;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal collision : std_logic := '0';
    signal restart   : std_logic := '0';
    signal playing   : std_logic;
    signal game_over : std_logic;
    signal sim_done  : boolean   := false;

    -- Second instance with a short GAME_OVER timeout, used only by the final
    -- auto-restart phase. The main dut keeps the (huge) default timeout so it
    -- never self-exits during this simulation, which is what lets the latching
    -- checks above it stay meaningful.
    constant c_FAST_TIMEOUT : positive := 8;
    signal playing_fast   : std_logic;
    signal game_over_fast : std_logic;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.game_fsm
        port map (
            clk_i       => clk,
            rst_i       => rst,
            collision_i => collision,
            restart_i   => restart,
            playing_o   => playing,
            game_over_o => game_over
        );

    dut_fast : entity work.game_fsm
        generic map (
            g_GAME_OVER_DIV => c_FAST_TIMEOUT
        )
        port map (
            clk_i       => clk,
            rst_i       => rst,
            collision_i => collision,
            restart_i   => restart,
            playing_o   => playing_fast,
            game_over_o => game_over_fast
        );

    -- Outputs must always be exact complements - one-hot over two states.
    -- Guarded against the time-0 initialization delta, where both outputs
    -- still hold 'U' because the driving assignments haven't run yet.
    assert (playing = '0' and game_over = '1') or (playing = '1' and game_over = '0')
             or now = 0 ns
        report "FAIL: playing_o and game_over_o are not complementary"
        severity error;

    watchdog : process
    begin
        wait for 2000 ns;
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

        procedure check_state (expect_playing : std_logic; msg : string) is
        begin
            assert playing = expect_playing
                report "FAIL: playing_o expected " & std_logic'image(expect_playing) &
                       " got " & std_logic'image(playing) & " (" & msg & ")"
                severity error;
        end procedure check_state;
    begin
        -- Reset holds PLAYING
        rst <= '1';
        step;
        check_state('1', "PLAYING after reset");

        rst <= '0';
        step;
        check_state('1', "still PLAYING after reset release, no collision");

        -- collision -> GAME_OVER
        collision <= '1';
        step;
        check_state('0', "GAME_OVER one edge after collision asserted");

        -- Latching: collision going away must not return to PLAYING
        collision <= '0';
        step;
        step;
        check_state('0', "still GAME_OVER after collision de-asserted (latched)");

        -- restart -> PLAYING
        restart <= '1';
        step;
        check_state('1', "PLAYING one edge after restart asserted");

        -- restart while already PLAYING is a no-op
        step;
        check_state('1', "restart held while PLAYING is harmless");
        restart <= '0';
        step;
        check_state('1', "still PLAYING after restart released");

        -- Back to GAME_OVER, then rst_i (not restart_i) forces PLAYING
        collision <= '1';
        step;
        check_state('0', "GAME_OVER again");
        collision <= '0';
        rst <= '1';
        step;
        check_state('1', "rst_i forces PLAYING out of GAME_OVER");
        rst <= '0';

        -- Auto-restart: enter GAME_OVER, drop collision, and let the timeout
        -- return dut_fast to PLAYING with no restart_i and no rst_i.
        rst       <= '1';
        restart   <= '0';
        collision <= '0';
        step;
        rst <= '0';
        step;
        assert playing_fast = '1'
            report "FAIL: dut_fast should start in PLAYING" severity error;

        collision <= '1';
        step;
        assert playing_fast = '0'
            report "FAIL: dut_fast should be in GAME_OVER after collision" severity error;
        collision <= '0';

        -- Not yet: still well inside the timeout window
        step;
        step;
        assert playing_fast = '0'
            report "FAIL: dut_fast left GAME_OVER too early - timeout not honoured"
            severity error;

        -- Past the timeout it must return on its own
        for i in 1 to c_FAST_TIMEOUT + 4 loop
            step;
        end loop;
        assert playing_fast = '1'
            report "FAIL: dut_fast did not auto-restart to PLAYING after the timeout"
            severity error;

        -- The main dut, with its default (very long) timeout, must still be
        -- sitting in GAME_OVER - proving the exit was the timeout, not something
        -- common to both instances.
        assert game_over = '1'
            report "FAIL: main dut left GAME_OVER without restart_i or its own timeout"
            severity error;

        report "PASS: game_fsm verified - reset to PLAYING, collision -> GAME_OVER, state latches, restart -> PLAYING, rst_i override, outputs complementary, and GAME_OVER auto-restarts after its timeout"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

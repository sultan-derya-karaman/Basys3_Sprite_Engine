--------------------------------------------------------------------------------
-- game_fsm
--
-- Two-state game state machine:
--   PLAYING   - normal play; a collision ends the game
--   GAME_OVER - frozen; restart_i returns to PLAYING
--
-- Reusable and self-contained: knows nothing about sprites, rendering, or
-- buttons - just a collision event in, a restart event in, and the state
-- out. Whoever instantiates it decides what "disable movement" means
-- (sprite_manager gates its movement buttons with playing_o).
--
-- rst_i also forces PLAYING, so a board-level reset always starts a fresh
-- game regardless of restart_i.
--
-- GAME_OVER is also self-exiting: after g_GAME_OVER_DIV clocks it returns
-- to PLAYING on its own, so the game auto-restarts without any input. The
-- timeout counter is a clock_divider held in reset while PLAYING, so it
-- always measures from the moment GAME_OVER is entered rather than from a
-- free-running phase.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity game_fsm is
    generic (
        g_GAME_OVER_DIV : positive := 100_000_000   -- ~1 s @ 100 MHz
    );
    port (
        clk_i       : in  std_logic := '0';
        rst_i       : in  std_logic := '0';   -- synchronous, active-high
        collision_i : in  std_logic := '0';
        restart_i   : in  std_logic := '0';
        playing_o   : out std_logic;
        game_over_o : out std_logic
    );
end entity game_fsm;

architecture rtl of game_fsm is

    type t_state is (PLAYING, GAME_OVER);
    signal state : t_state := PLAYING;

    signal in_game_over : std_logic;
    signal timeout_rst  : std_logic;
    signal timeout_tick : std_logic;

begin

    in_game_over <= '1' when state = GAME_OVER else '0';
    timeout_rst  <= not in_game_over;   -- held in reset while PLAYING

    u_timeout : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_GAME_OVER_DIV
        )
        port map (
            clk_i  => clk_i,
            rst_i  => timeout_rst,
            tick_o => timeout_tick
        );

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                state <= PLAYING;
            else
                case state is
                    when PLAYING =>
                        if collision_i = '1' then
                            state <= GAME_OVER;
                        end if;
                    when GAME_OVER =>
                        if restart_i = '1' or timeout_tick = '1' then
                            state <= PLAYING;
                        end if;
                end case;
            end if;
        end if;
    end process;

    playing_o   <= '1' when state = PLAYING   else '0';
    game_over_o <= '1' when state = GAME_OVER else '0';

end architecture rtl;

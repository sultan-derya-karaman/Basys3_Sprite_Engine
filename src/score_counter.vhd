--------------------------------------------------------------------------------
-- score_counter
--
-- Counts events. event_i is treated as a LEVEL and edge-detected internally,
-- so one collision episode (collision stays high for as long as the sprites
-- overlap) scores exactly one point rather than one per clock cycle. That
-- also makes the module reusable whether the caller supplies a level or a
-- single-cycle pulse.
--
-- Saturates at all-ones instead of wrapping - a score silently rolling back
-- to 0 would be worse than sticking at maximum.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity score_counter is
    generic (
        g_SCORE_WIDTH : positive := 16
    );
    port (
        clk_i   : in  std_logic := '0';
        rst_i   : in  std_logic := '0';   -- synchronous, active-high
        event_i : in  std_logic := '0';   -- one point per rising edge
        clear_i : in  std_logic := '0';   -- restart: zero the score
        score_o : out unsigned(g_SCORE_WIDTH - 1 downto 0)
    );
end entity score_counter;

architecture rtl of score_counter is

    constant c_SCORE_MAX : unsigned(g_SCORE_WIDTH - 1 downto 0) := (others => '1');

    signal score_reg : unsigned(g_SCORE_WIDTH - 1 downto 0) := (others => '0');
    signal event_d   : std_logic := '0';

begin

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            -- Tracked unconditionally (even during reset/clear) so that
            -- releasing reset while event_i is already high cannot fabricate
            -- a phantom rising edge and score a spurious point.
            event_d <= event_i;

            if rst_i = '1' or clear_i = '1' then
                score_reg <= (others => '0');
            elsif event_i = '1' and event_d = '0' then
                if score_reg /= c_SCORE_MAX then
                    score_reg <= score_reg + 1;
                end if;
            end if;
        end if;
    end process;

    score_o <= score_reg;

end architecture rtl;

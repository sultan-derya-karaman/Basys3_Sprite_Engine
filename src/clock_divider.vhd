--------------------------------------------------------------------------------
-- clock_divider
--
-- Generic, board-agnostic timing primitive. Counts g_DIV_COUNT clock cycles
-- and emits a single-cycle pulse on tick_o. Reusable anywhere a slow, precise
-- tick is needed (LED heartbeats, debounce timers, animation-frame clocks).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity clock_divider is
    generic (
        g_DIV_COUNT : positive := 50_000_000  -- clock cycles per tick
    );
    port (
        clk_i  : in  std_logic;
        rst_i  : in  std_logic;               -- synchronous, active-high
        tick_o : out std_logic                -- one-cycle pulse every g_DIV_COUNT cycles
    );
end entity clock_divider;

architecture rtl of clock_divider is
    signal count : natural range 0 to g_DIV_COUNT - 1 := 0;
begin

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                count  <= 0;
                tick_o <= '0';
            elsif count = g_DIV_COUNT - 1 then
                count  <= 0;
                tick_o <= '1';
            else
                count  <= count + 1;
                tick_o <= '0';
            end if;
        end if;
    end process;

end architecture rtl;

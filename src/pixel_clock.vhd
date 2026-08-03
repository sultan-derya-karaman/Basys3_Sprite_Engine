--------------------------------------------------------------------------------
-- pixel_clock
--
-- Divides a 100 MHz input clock by 4 to produce a ~25 MHz VGA pixel clock
-- (nominal 640x480@60Hz pixel clock is 25.175 MHz; this is close enough for
-- virtually all monitors). Output is routed through a BUFG since it drives
-- other synchronous logic as a clock, not just a data signal.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity pixel_clock is
    port (
        clk_i       : in  std_logic;   -- 100 MHz
        rst_i       : in  std_logic;   -- synchronous, active-high, in the clk_i domain
        clk_pixel_o : out std_logic    -- ~25 MHz, buffered
    );
end entity pixel_clock;

architecture rtl of pixel_clock is
    signal count         : unsigned(1 downto 0) := (others => '0');
    signal clk_pixel_int : std_logic;
begin

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                count <= (others => '0');
            else
                count <= count + 1;
            end if;
        end if;
    end process;

    clk_pixel_int <= count(1);  -- toggles every 2 clk_i cycles -> divide by 4, 50% duty

    u_bufg : BUFG
        port map (
            I => clk_pixel_int,
            O => clk_pixel_o
        );

end architecture rtl;

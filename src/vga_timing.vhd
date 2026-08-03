--------------------------------------------------------------------------------
-- vga_timing
--
-- Generic VGA timing generator. Drives hsync/vsync and exposes the current
-- pixel coordinate plus a video_on flag. Carries no color/pixel data - pure
-- timing, reusable for any resolution by overriding the generics (defaults
-- are standard 640x480@60Hz, driven from a ~25 MHz pixel clock).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_timing is
    generic (
        g_H_VISIBLE : natural := 640;
        g_H_FRONT   : natural := 16;
        g_H_SYNC    : natural := 96;
        g_H_BACK    : natural := 48;
        g_V_VISIBLE : natural := 480;
        g_V_FRONT   : natural := 10;
        g_V_SYNC    : natural := 2;
        g_V_BACK    : natural := 33
    );
    port (
        clk_i      : in  std_logic;   -- pixel clock domain
        rst_i      : in  std_logic;   -- synchronous, active-high, in the clk_i domain
        hsync_o    : out std_logic;
        vsync_o    : out std_logic;
        video_on_o : out std_logic;                  -- '1' during the visible area
        pixel_x_o  : out unsigned(9 downto 0);        -- valid range [0, g_H_VISIBLE-1] when video_on_o = '1'
        pixel_y_o  : out unsigned(9 downto 0)         -- valid range [0, g_V_VISIBLE-1] when video_on_o = '1'
    );
end entity vga_timing;

architecture rtl of vga_timing is

    constant c_H_TOTAL : natural := g_H_VISIBLE + g_H_FRONT + g_H_SYNC + g_H_BACK;
    constant c_V_TOTAL : natural := g_V_VISIBLE + g_V_FRONT + g_V_SYNC + g_V_BACK;

    constant c_H_SYNC_START : natural := g_H_VISIBLE + g_H_FRONT;
    constant c_H_SYNC_END   : natural := c_H_SYNC_START + g_H_SYNC - 1;

    constant c_V_SYNC_START : natural := g_V_VISIBLE + g_V_FRONT;
    constant c_V_SYNC_END   : natural := c_V_SYNC_START + g_V_SYNC - 1;

    signal h_count : unsigned(9 downto 0) := (others => '0');
    signal v_count : unsigned(9 downto 0) := (others => '0');

begin

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                h_count <= (others => '0');
                v_count <= (others => '0');
            elsif h_count = c_H_TOTAL - 1 then
                h_count <= (others => '0');
                if v_count = c_V_TOTAL - 1 then
                    v_count <= (others => '0');
                else
                    v_count <= v_count + 1;
                end if;
            else
                h_count <= h_count + 1;
            end if;
        end if;
    end process;

    hsync_o <= '0' when (h_count >= c_H_SYNC_START and h_count <= c_H_SYNC_END) else '1';
    vsync_o <= '0' when (v_count >= c_V_SYNC_START and v_count <= c_V_SYNC_END) else '1';

    video_on_o <= '1' when (h_count < g_H_VISIBLE and v_count < g_V_VISIBLE) else '0';

    pixel_x_o <= h_count;
    pixel_y_o <= v_count;

end architecture rtl;

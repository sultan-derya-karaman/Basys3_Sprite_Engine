--------------------------------------------------------------------------------
-- pixel_generator
--
-- Decides the RGB color for the current pixel. Knows nothing about VGA
-- timing - only pixel_x_i, pixel_y_i, and video_on_i. This checkpoint draws
-- a single centered square; the interface is intentionally generic enough
-- that a future sprite renderer can replace this module without changing
-- vga_timing or the rest of basys3_top's wiring shape. Purely combinational -
-- no clock or reset needed for this implementation.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pixel_generator is
    generic (
        g_H_VISIBLE   : natural := 640;
        g_V_VISIBLE   : natural := 480;
        g_SQUARE_SIZE : natural := 32
    );
    port (
        pixel_x_i  : in  unsigned(9 downto 0);
        pixel_y_i  : in  unsigned(9 downto 0);
        video_on_i : in  std_logic;
        red_o      : out std_logic_vector(3 downto 0);
        green_o    : out std_logic_vector(3 downto 0);
        blue_o     : out std_logic_vector(3 downto 0)
    );
end entity pixel_generator;

architecture rtl of pixel_generator is

    constant c_SQUARE_LEFT   : natural := (g_H_VISIBLE - g_SQUARE_SIZE) / 2;
    constant c_SQUARE_RIGHT  : natural := c_SQUARE_LEFT + g_SQUARE_SIZE - 1;
    constant c_SQUARE_TOP    : natural := (g_V_VISIBLE - g_SQUARE_SIZE) / 2;
    constant c_SQUARE_BOTTOM : natural := c_SQUARE_TOP + g_SQUARE_SIZE - 1;

    signal in_square : std_logic;

begin

    in_square <= '1' when (pixel_x_i >= c_SQUARE_LEFT and pixel_x_i <= c_SQUARE_RIGHT and
                            pixel_y_i >= c_SQUARE_TOP and pixel_y_i <= c_SQUARE_BOTTOM)
                 else '0';

    red_o   <= (others => '1') when (video_on_i = '1' and in_square = '1') else (others => '0');
    green_o <= (others => '1') when (video_on_i = '1' and in_square = '1') else (others => '0');
    blue_o  <= (others => '1') when (video_on_i = '1' and in_square = '1') else (others => '0');

end architecture rtl;

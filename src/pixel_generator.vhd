--------------------------------------------------------------------------------
-- pixel_generator
--
-- Decides the RGB color for the current pixel. Knows nothing about VGA
-- timing - only pixel_x_i, pixel_y_i, and video_on_i. This is a thin
-- pass-through to sprite_renderer, which does the actual work; keeping this
-- module as the stable interface basys3_top talks to means the rendering
-- implementation behind it (geometric square, ROM-based sprite, and
-- whatever replaces sprite_renderer later) can change without touching
-- basys3_top's wiring shape.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pixel_generator is
    generic (
        g_H_VISIBLE   : natural := 640;
        g_V_VISIBLE   : natural := 480;
        g_SPRITE_SIZE : natural := 32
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
begin

    u_sprite_renderer : entity work.sprite_renderer
        generic map (
            g_H_VISIBLE   => g_H_VISIBLE,
            g_V_VISIBLE   => g_V_VISIBLE,
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            pixel_x_i  => pixel_x_i,
            pixel_y_i  => pixel_y_i,
            video_on_i => video_on_i,
            red_o      => red_o,
            green_o    => green_o,
            blue_o     => blue_o
        );

end architecture rtl;

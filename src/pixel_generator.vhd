--------------------------------------------------------------------------------
-- pixel_generator
--
-- Decides the RGB color for the current pixel. Knows nothing about VGA
-- timing - only pixel_x_i, pixel_y_i, and video_on_i. Internally wires
-- sprite_controller (decides where the sprite is and whether it's enabled)
-- into sprite_renderer (decides what color results). Keeping this module as
-- the stable interface basys3_top talks to means everything behind it -
-- how many sprites, how they move, what controls them - can change without
-- touching basys3_top's wiring shape.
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

    signal sprite_x      : unsigned(9 downto 0);
    signal sprite_y      : unsigned(9 downto 0);
    signal sprite_enable : std_logic;

begin

    u_sprite_controller : entity work.sprite_controller
        generic map (
            g_H_VISIBLE   => g_H_VISIBLE,
            g_V_VISIBLE   => g_V_VISIBLE,
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            sprite_x      => sprite_x,
            sprite_y      => sprite_y,
            sprite_enable => sprite_enable
        );

    u_sprite_renderer : entity work.sprite_renderer
        generic map (
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            pixel_x_i       => pixel_x_i,
            pixel_y_i       => pixel_y_i,
            video_on_i      => video_on_i,
            sprite_x_i      => sprite_x,
            sprite_y_i      => sprite_y,
            sprite_enable_i => sprite_enable,
            red_o           => red_o,
            green_o         => green_o,
            blue_o          => blue_o
        );

end architecture rtl;

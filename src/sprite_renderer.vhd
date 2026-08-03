--------------------------------------------------------------------------------
-- sprite_renderer
--
-- Draws one sprite, centered on screen, sourced entirely from sprite_rom.
-- Translates screen coordinates (pixel_x_i/pixel_y_i) into local sprite
-- coordinates, checks whether the current pixel is inside the sprite's
-- bounding box, and looks up sprite_rom only for pixels that are. White
-- where sprite_bit = '1', black everywhere else (background, and sprite
-- pixels where sprite_bit = '0').
--
-- No movement, no animation, no multiple sprites, no transparency, no
-- scaling - one static sprite, one position, one shape, straight from ROM.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_renderer is
    generic (
        g_H_VISIBLE   : natural := 640;
        g_V_VISIBLE   : natural := 480;
        g_SPRITE_SIZE : natural := 32   -- must match sprite_rom's fixed 32x32 size
    );
    port (
        pixel_x_i  : in  unsigned(9 downto 0);
        pixel_y_i  : in  unsigned(9 downto 0);
        video_on_i : in  std_logic;
        red_o      : out std_logic_vector(3 downto 0);
        green_o    : out std_logic_vector(3 downto 0);
        blue_o     : out std_logic_vector(3 downto 0)
    );
end entity sprite_renderer;

architecture rtl of sprite_renderer is

    constant c_SPRITE_LEFT : natural := (g_H_VISIBLE - g_SPRITE_SIZE) / 2;
    constant c_SPRITE_TOP  : natural := (g_V_VISIBLE - g_SPRITE_SIZE) / 2;

    signal in_sprite      : std_logic;
    signal sprite_x_local : unsigned(4 downto 0);
    signal sprite_y_local : unsigned(4 downto 0);
    signal sprite_bit     : std_logic;

begin

    in_sprite <= '1' when (pixel_x_i >= c_SPRITE_LEFT and pixel_x_i < c_SPRITE_LEFT + g_SPRITE_SIZE and
                            pixel_y_i >= c_SPRITE_TOP and pixel_y_i < c_SPRITE_TOP + g_SPRITE_SIZE)
                 else '0';

    -- Only meaningful while in_sprite = '1'; sprite_rom is purely combinational
    -- and cheap, so the alternative (feeding it a fixed dummy address outside
    -- the sprite) would add complexity for no benefit - the final color mux
    -- below already ignores sprite_bit whenever in_sprite = '0'.
    sprite_x_local <= resize(pixel_x_i - c_SPRITE_LEFT, sprite_x_local'length) when in_sprite = '1'
                       else (others => '0');
    sprite_y_local <= resize(pixel_y_i - c_SPRITE_TOP, sprite_y_local'length) when in_sprite = '1'
                       else (others => '0');

    u_sprite_rom : entity work.sprite_rom
        port map (
            sprite_x_local => sprite_x_local,
            sprite_y_local => sprite_y_local,
            sprite_bit     => sprite_bit
        );

    red_o   <= (others => '1') when (video_on_i = '1' and in_sprite = '1' and sprite_bit = '1') else (others => '0');
    green_o <= (others => '1') when (video_on_i = '1' and in_sprite = '1' and sprite_bit = '1') else (others => '0');
    blue_o  <= (others => '1') when (video_on_i = '1' and in_sprite = '1' and sprite_bit = '1') else (others => '0');

end architecture rtl;

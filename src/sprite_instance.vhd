--------------------------------------------------------------------------------
-- sprite_instance
--
-- Decides whether ONE sprite has a lit (opaque) pixel at the current screen
-- coordinate. Translates screen coordinates into local sprite coordinates
-- relative to sprite_x_i/sprite_y_i, checks the bounding box, and looks up
-- sprite_rom only for pixels inside it. Extracted from sprite_renderer so
-- that supporting multiple sprites is a matter of instantiating this
-- entity multiple times (e.g. in a generate loop) and combining their
-- pixel_lit_o outputs - not rewriting the per-sprite logic itself.
--
-- No color decision here (that's sprite_renderer's job, since combining/
-- prioritizing multiple lit sprites is a renderer-level concern) and no
-- movement/animation logic (that's sprite_controller's).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_instance is
    generic (
        g_SPRITE_SIZE : natural := 32   -- must match sprite_rom's fixed 32x32 size
    );
    port (
        pixel_x_i       : in  unsigned(9 downto 0);
        pixel_y_i       : in  unsigned(9 downto 0);
        sprite_x_i      : in  unsigned(9 downto 0);
        sprite_y_i      : in  unsigned(9 downto 0);
        sprite_enable_i : in  std_logic;
        frame_index_i   : in  unsigned(0 downto 0) := (others => '0');
        pixel_lit_o     : out std_logic   -- '1' when this sprite is opaque here
    );
end entity sprite_instance;

architecture rtl of sprite_instance is

    signal in_sprite      : std_logic;
    signal sprite_x_local : unsigned(4 downto 0);
    signal sprite_y_local : unsigned(4 downto 0);
    signal sprite_bit     : std_logic;

begin

    in_sprite <= '1' when (sprite_enable_i = '1' and
                            pixel_x_i >= sprite_x_i and pixel_x_i < sprite_x_i + g_SPRITE_SIZE and
                            pixel_y_i >= sprite_y_i and pixel_y_i < sprite_y_i + g_SPRITE_SIZE)
                 else '0';

    -- Only meaningful while in_sprite = '1'; sprite_rom is purely combinational
    -- and cheap, so the alternative (feeding it a fixed dummy address outside
    -- the sprite) would add complexity for no benefit - pixel_lit_o already
    -- ignores sprite_bit whenever in_sprite = '0'.
    sprite_x_local <= resize(pixel_x_i - sprite_x_i, sprite_x_local'length) when in_sprite = '1'
                       else (others => '0');
    sprite_y_local <= resize(pixel_y_i - sprite_y_i, sprite_y_local'length) when in_sprite = '1'
                       else (others => '0');

    u_sprite_rom : entity work.sprite_rom
        port map (
            sprite_x_local => sprite_x_local,
            sprite_y_local => sprite_y_local,
            frame_index    => frame_index_i,
            sprite_bit     => sprite_bit
        );

    pixel_lit_o <= in_sprite and sprite_bit;

end architecture rtl;

--------------------------------------------------------------------------------
-- collision_detector
--
-- Axis-aligned bounding-box (AABB) overlap check between two same-size
-- sprites. collision_o = '1' when both sprites are enabled and their
-- g_SPRITE_SIZE x g_SPRITE_SIZE boxes overlap on both axes. Purely
-- combinational, knows nothing about rendering, movement, or animation -
-- just a position/enable comparison, reusable for any pair of sprites.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity collision_detector is
    generic (
        g_SPRITE_SIZE : natural := 32
    );
    port (
        sprite1_x_i      : in  unsigned(9 downto 0);
        sprite1_y_i      : in  unsigned(9 downto 0);
        sprite1_enable_i : in  std_logic;
        sprite2_x_i      : in  unsigned(9 downto 0);
        sprite2_y_i      : in  unsigned(9 downto 0);
        sprite2_enable_i : in  std_logic;
        collision_o      : out std_logic
    );
end entity collision_detector;

architecture rtl of collision_detector is
begin

    -- Two axis-aligned boxes overlap iff they overlap on both X and Y:
    -- each box's left edge must be strictly less than the other's right
    -- edge. Edge-touching (e.g. box1 right edge == box2 left edge) does
    -- not count as a collision.
    collision_o <= '1' when (sprite1_enable_i = '1' and sprite2_enable_i = '1' and
                             sprite1_x_i < sprite2_x_i + g_SPRITE_SIZE and
                             sprite2_x_i < sprite1_x_i + g_SPRITE_SIZE and
                             sprite1_y_i < sprite2_y_i + g_SPRITE_SIZE and
                             sprite2_y_i < sprite1_y_i + g_SPRITE_SIZE)
                  else '0';

end architecture rtl;

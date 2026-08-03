--------------------------------------------------------------------------------
-- sprite_controller
--
-- Owns the sprite's position and enable state. For now, position is static
-- (centered on screen) and sprite_enable is always '1' - no movement,
-- buttons, animation, collision, or multiple sprites yet. This is the
-- module future checkpoints will extend to react to buttons/timers; nothing
-- downstream needs to change when they do, since sprite_x/sprite_y/
-- sprite_enable is already the interface sprite_renderer consumes.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_controller is
    generic (
        g_H_VISIBLE   : natural := 640;
        g_V_VISIBLE   : natural := 480;
        g_SPRITE_SIZE : natural := 32
    );
    port (
        sprite_x      : out unsigned(9 downto 0);
        sprite_y      : out unsigned(9 downto 0);
        sprite_enable : out std_logic
    );
end entity sprite_controller;

architecture rtl of sprite_controller is
begin

    sprite_x      <= to_unsigned((g_H_VISIBLE - g_SPRITE_SIZE) / 2, sprite_x'length);
    sprite_y      <= to_unsigned((g_V_VISIBLE - g_SPRITE_SIZE) / 2, sprite_y'length);
    sprite_enable <= '1';

end architecture rtl;

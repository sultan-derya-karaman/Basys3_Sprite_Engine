--------------------------------------------------------------------------------
-- sprite_renderer
--
-- Decides the final pixel color from video_on_i and however many sprites
-- report a lit (opaque) pixel here. Currently instantiates exactly one
-- sprite_instance - white where it's lit, black everywhere else - so
-- on-screen behavior is unchanged from before this refactor. Adding a
-- second sprite in a future checkpoint means instantiating another
-- sprite_instance (or a generate loop over an array from sprite_manager)
-- and OR-ing/prioritizing the additional pixel_lit_o into the color
-- decision below - no change to sprite_instance itself, and no change to
-- this entity's external interface.
--
-- External interface (ports/generics) is unchanged from before this
-- checkpoint - sprite_manager/pixel_generator require no changes on this
-- module's account.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_renderer is
    generic (
        g_SPRITE_SIZE : natural := 32   -- must match sprite_rom's fixed 32x32 size
    );
    port (
        pixel_x_i       : in  unsigned(9 downto 0);
        pixel_y_i       : in  unsigned(9 downto 0);
        video_on_i      : in  std_logic;
        sprite_x_i      : in  unsigned(9 downto 0);
        sprite_y_i      : in  unsigned(9 downto 0);
        sprite_enable_i : in  std_logic;
        frame_index_i   : in  unsigned(0 downto 0) := (others => '0');
        red_o           : out std_logic_vector(3 downto 0);
        green_o         : out std_logic_vector(3 downto 0);
        blue_o          : out std_logic_vector(3 downto 0)
    );
end entity sprite_renderer;

architecture rtl of sprite_renderer is

    signal pixel_lit : std_logic;

begin

    u_sprite0 : entity work.sprite_instance
        generic map (
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            pixel_x_i       => pixel_x_i,
            pixel_y_i       => pixel_y_i,
            sprite_x_i      => sprite_x_i,
            sprite_y_i      => sprite_y_i,
            sprite_enable_i => sprite_enable_i,
            frame_index_i   => frame_index_i,
            pixel_lit_o     => pixel_lit
        );

    red_o   <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');
    green_o <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');
    blue_o  <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');

end architecture rtl;

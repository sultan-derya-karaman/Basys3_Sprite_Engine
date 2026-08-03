--------------------------------------------------------------------------------
-- sprite_renderer
--
-- Decides the final pixel color from video_on_i and however many sprites
-- report a lit (opaque) pixel here. Since Checkpoint 11: two
-- sprite_instance instantiations, OR-ed together - white where either is
-- lit, black otherwise. sprite2_* inputs default to disabled/'0' so any
-- instantiation that doesn't mention them (none currently) still elaborates
-- as a single-sprite renderer. No change to sprite_instance itself.
--
-- Adding a third+ sprite means one more sprite_instance and one more term
-- OR-ed into pixel_lit - the same shape as this checkpoint's addition.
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
        sprite2_x_i           : in  unsigned(9 downto 0) := (others => '0');
        sprite2_y_i           : in  unsigned(9 downto 0) := (others => '0');
        sprite2_enable_i      : in  std_logic := '0';
        sprite2_frame_index_i : in  unsigned(0 downto 0) := (others => '0');
        red_o           : out std_logic_vector(3 downto 0);
        green_o         : out std_logic_vector(3 downto 0);
        blue_o          : out std_logic_vector(3 downto 0)
    );
end entity sprite_renderer;

architecture rtl of sprite_renderer is

    signal pixel_lit_1 : std_logic;
    signal pixel_lit_2 : std_logic;
    signal pixel_lit   : std_logic;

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
            pixel_lit_o     => pixel_lit_1
        );

    u_sprite1 : entity work.sprite_instance
        generic map (
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            pixel_x_i       => pixel_x_i,
            pixel_y_i       => pixel_y_i,
            sprite_x_i      => sprite2_x_i,
            sprite_y_i      => sprite2_y_i,
            sprite_enable_i => sprite2_enable_i,
            frame_index_i   => sprite2_frame_index_i,
            pixel_lit_o     => pixel_lit_2
        );

    pixel_lit <= pixel_lit_1 or pixel_lit_2;

    red_o   <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');
    green_o <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');
    blue_o  <= (others => '1') when (video_on_i = '1' and pixel_lit = '1') else (others => '0');

end architecture rtl;

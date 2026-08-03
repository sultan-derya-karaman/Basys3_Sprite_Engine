--------------------------------------------------------------------------------
-- pixel_generator
--
-- Decides the RGB color for the current pixel, from pixel_x_i/pixel_y_i/
-- video_on_i. Internally wires sprite_manager (owns the sprite(s): where
-- they are, whether enabled, which animation frame) into sprite_renderer
-- (decides what color results). Keeping this module as the stable
-- interface basys3_top talks to means everything behind it - how many
-- sprites, how they move, what controls them - can change without
-- touching basys3_top's wiring shape.
--
-- clk_i/rst_i/btnu_i..btnc_i are passed straight through to
-- sprite_manager (this module adds no logic of its own on them) - the
-- real clock/reset/button connection lives at the basys3_top level; this
-- is just a pass-through link in that chain. Note: clk_i is the system
-- clock (100 MHz), not the pixel clock that drives pixel_x_i/pixel_y_i/
-- video_on_i - sprite_manager's movement/debounce timing generics are
-- calibrated for 100 MHz. sprite_x/sprite_y therefore cross from the
-- 100 MHz domain into the pixel-clock domain as plain combinational
-- signals into sprite_renderer (no registers on that path to go
-- metastable); since position changes far slower than a frame, the only
-- practical effect is a very occasional single-frame tear if a move lands
-- mid-frame - accepted for now, revisit if it's ever visible on hardware.
--
-- clk_i/rst_i/btnu_i..btnc_i default to '0' so pixel_generator_tb.vhd
-- (which only exercises rendering, not movement) doesn't need updating -
-- same reasoning as sprite_controller's defaults.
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
        clk_i      : in  std_logic := '0';   -- system clock (100 MHz), drives sprite_controller only
        rst_i      : in  std_logic := '0';   -- synchronous, active-high, clk_i domain
        btnu_i     : in  std_logic := '0';
        btnd_i     : in  std_logic := '0';
        btnl_i     : in  std_logic := '0';
        btnr_i     : in  std_logic := '0';
        btnc_i     : in  std_logic := '0';
        red_o      : out std_logic_vector(3 downto 0);
        green_o    : out std_logic_vector(3 downto 0);
        blue_o     : out std_logic_vector(3 downto 0);
        collision_o : out std_logic;
        game_over_o : out std_logic
    );
end entity pixel_generator;

architecture rtl of pixel_generator is

    signal sprite_x      : unsigned(9 downto 0);
    signal sprite_y      : unsigned(9 downto 0);
    signal sprite_enable : std_logic;
    signal frame_index   : unsigned(0 downto 0);
    signal sprite2_x           : unsigned(9 downto 0);
    signal sprite2_y           : unsigned(9 downto 0);
    signal sprite2_enable      : std_logic;
    signal sprite2_frame_index : unsigned(0 downto 0);

begin

    u_sprite_manager : entity work.sprite_manager
        generic map (
            g_H_VISIBLE   => g_H_VISIBLE,
            g_V_VISIBLE   => g_V_VISIBLE,
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            clk_i         => clk_i,
            rst_i         => rst_i,
            btnu_i        => btnu_i,
            btnd_i        => btnd_i,
            btnl_i        => btnl_i,
            btnr_i        => btnr_i,
            btnc_i        => btnc_i,
            sprite_x      => sprite_x,
            sprite_y      => sprite_y,
            sprite_enable => sprite_enable,
            frame_index   => frame_index,
            sprite2_x           => sprite2_x,
            sprite2_y           => sprite2_y,
            sprite2_enable      => sprite2_enable,
            sprite2_frame_index => sprite2_frame_index,
            collision           => collision_o,
            game_over           => game_over_o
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
            frame_index_i   => frame_index,
            sprite2_x_i           => sprite2_x,
            sprite2_y_i           => sprite2_y,
            sprite2_enable_i      => sprite2_enable,
            sprite2_frame_index_i => sprite2_frame_index,
            red_o           => red_o,
            green_o         => green_o,
            blue_o          => blue_o
        );

end architecture rtl;

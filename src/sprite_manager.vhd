--------------------------------------------------------------------------------
-- sprite_manager
--
-- Owns the set of sprites in the scene. Since Checkpoint 11: two
-- sprite_controller instances. Sprite 1 is unchanged - real buttons,
-- movement, animation. Sprite 2 is fixed: no buttons connected (defaults
-- to '0', so it never moves), positioned via g_SPRITE2_START_X/Y (an
-- absolute screen position, independent of g_H_VISIBLE/g_V_VISIBLE, so a
-- small synthetic test screen doesn't accidentally place it on top of
-- sprite 1 or need special-casing) - it still animates on its own
-- schedule, since sprite_controller's animation is unconditional.
--
-- Adding a third+ sprite means one more sprite_controller instance and one
-- more set of output ports - the same shape as this checkpoint's addition,
-- not a restructure.
--
-- Since Checkpoint 12: also instantiates collision_detector. Both sprites'
-- position/enable are held in internal signals (sprite1_*_s / sprite2_*_s)
-- which feed both collision_detector and the corresponding output ports -
-- output ports must not be read, so they can't be used as the source for
-- the collision comparison directly.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_manager is
    generic (
        g_H_VISIBLE           : natural  := 640;
        g_V_VISIBLE           : natural  := 480;
        g_SPRITE_SIZE         : natural  := 32;
        g_MOVE_TICK_DIV       : positive := 1_000_000;
        g_DEBOUNCE_TICK_DIV   : positive := 100_000;
        g_DEBOUNCE_STABLE_CNT : positive := 3;
        g_ANIM_TICK_DIV       : positive := 50_000_000;
        g_SPRITE2_START_X     : natural  := 200;  -- absolute, fixed position for sprite 2
        g_SPRITE2_START_Y     : natural  := 150
    );
    port (
        clk_i         : in  std_logic := '0';
        rst_i         : in  std_logic := '0';
        btnu_i        : in  std_logic := '0';
        btnd_i        : in  std_logic := '0';
        btnl_i        : in  std_logic := '0';
        btnr_i        : in  std_logic := '0';
        btnc_i        : in  std_logic := '0';
        sprite_x      : out unsigned(9 downto 0);
        sprite_y      : out unsigned(9 downto 0);
        sprite_enable : out std_logic;
        frame_index   : out unsigned(0 downto 0);
        sprite2_x            : out unsigned(9 downto 0);
        sprite2_y             : out unsigned(9 downto 0);
        sprite2_enable        : out std_logic;
        sprite2_frame_index   : out unsigned(0 downto 0);
        collision            : out std_logic
    );
end entity sprite_manager;

architecture rtl of sprite_manager is

    -- Internal copies: read by collision_detector and driven onto the
    -- like-named output ports below (output ports themselves must not be read).
    signal sprite1_x_s      : unsigned(9 downto 0);
    signal sprite1_y_s      : unsigned(9 downto 0);
    signal sprite1_enable_s : std_logic;
    signal sprite2_x_s      : unsigned(9 downto 0);
    signal sprite2_y_s      : unsigned(9 downto 0);
    signal sprite2_enable_s : std_logic;

begin

    sprite_x      <= sprite1_x_s;
    sprite_y      <= sprite1_y_s;
    sprite_enable <= sprite1_enable_s;

    sprite2_x      <= sprite2_x_s;
    sprite2_y      <= sprite2_y_s;
    sprite2_enable <= sprite2_enable_s;

    u_sprite_controller : entity work.sprite_controller
        generic map (
            g_H_VISIBLE           => g_H_VISIBLE,
            g_V_VISIBLE           => g_V_VISIBLE,
            g_SPRITE_SIZE         => g_SPRITE_SIZE,
            g_MOVE_TICK_DIV       => g_MOVE_TICK_DIV,
            g_DEBOUNCE_TICK_DIV   => g_DEBOUNCE_TICK_DIV,
            g_DEBOUNCE_STABLE_CNT => g_DEBOUNCE_STABLE_CNT,
            g_ANIM_TICK_DIV       => g_ANIM_TICK_DIV
        )
        port map (
            clk_i         => clk_i,
            rst_i         => rst_i,
            btnu_i        => btnu_i,
            btnd_i        => btnd_i,
            btnl_i        => btnl_i,
            btnr_i        => btnr_i,
            btnc_i        => btnc_i,
            sprite_x      => sprite1_x_s,
            sprite_y      => sprite1_y_s,
            sprite_enable => sprite1_enable_s,
            frame_index   => frame_index
        );

    -- Sprite 2: fixed position, no buttons connected (defaults to '0' -> never moves)
    u_sprite_controller_2 : entity work.sprite_controller
        generic map (
            g_H_VISIBLE           => g_H_VISIBLE,
            g_V_VISIBLE           => g_V_VISIBLE,
            g_SPRITE_SIZE         => g_SPRITE_SIZE,
            g_START_X             => g_SPRITE2_START_X,
            g_START_Y             => g_SPRITE2_START_Y,
            g_MOVE_TICK_DIV       => g_MOVE_TICK_DIV,
            g_DEBOUNCE_TICK_DIV   => g_DEBOUNCE_TICK_DIV,
            g_DEBOUNCE_STABLE_CNT => g_DEBOUNCE_STABLE_CNT,
            g_ANIM_TICK_DIV       => g_ANIM_TICK_DIV
        )
        port map (
            clk_i         => clk_i,
            rst_i         => rst_i,
            sprite_x      => sprite2_x_s,
            sprite_y      => sprite2_y_s,
            sprite_enable => sprite2_enable_s,
            frame_index   => sprite2_frame_index
        );

    u_collision_detector : entity work.collision_detector
        generic map (
            g_SPRITE_SIZE => g_SPRITE_SIZE
        )
        port map (
            sprite1_x_i      => sprite1_x_s,
            sprite1_y_i      => sprite1_y_s,
            sprite1_enable_i => sprite1_enable_s,
            sprite2_x_i      => sprite2_x_s,
            sprite2_y_i      => sprite2_y_s,
            sprite2_enable_i => sprite2_enable_s,
            collision_o      => collision
        );

end architecture rtl;

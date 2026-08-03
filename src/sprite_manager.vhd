--------------------------------------------------------------------------------
-- sprite_manager
--
-- Owns the set of sprites in the scene. For now, exactly one
-- sprite_controller instance, forwarded straight through - a pure
-- pass-through wrapper, no logic of its own. This is the seam future
-- checkpoints extend for multiple sprites (an array of sprite_controller
-- instances, a chosen/muxed output, etc.) without changing what sits above
-- it (sprite_renderer's inputs) or below it (sprite_controller itself).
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
        g_ANIM_TICK_DIV       : positive := 50_000_000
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
        frame_index   : out unsigned(0 downto 0)
    );
end entity sprite_manager;

architecture rtl of sprite_manager is
begin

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
            sprite_x      => sprite_x,
            sprite_y      => sprite_y,
            sprite_enable => sprite_enable,
            frame_index   => frame_index
        );

end architecture rtl;

--------------------------------------------------------------------------------
-- sprite_controller_tb
--
-- Self-checking testbench for sprite_controller. Purely combinational,
-- generic-driven constant outputs - no signal to sweep, so this checks the
-- centering formula against two different generic combinations (not just
-- the default 640x480x32) to confirm it's genuinely generic, plus confirms
-- sprite_enable is always '1'.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_controller_tb is
end entity sprite_controller_tb;

architecture sim of sprite_controller_tb is

    signal sprite_x_a      : unsigned(9 downto 0);
    signal sprite_y_a      : unsigned(9 downto 0);
    signal sprite_enable_a : std_logic;

    signal sprite_x_b      : unsigned(9 downto 0);
    signal sprite_y_b      : unsigned(9 downto 0);
    signal sprite_enable_b : std_logic;

begin

    -- default generics: 640x480 screen, 32x32 sprite -> expect (304, 224)
    dut_default : entity work.sprite_controller
        port map (
            sprite_x      => sprite_x_a,
            sprite_y      => sprite_y_a,
            sprite_enable => sprite_enable_a
        );

    -- custom generics: 40x36 screen, 32x32 sprite -> expect (4, 2)
    dut_custom : entity work.sprite_controller
        generic map (
            g_H_VISIBLE   => 40,
            g_V_VISIBLE   => 36,
            g_SPRITE_SIZE => 32
        )
        port map (
            sprite_x      => sprite_x_b,
            sprite_y      => sprite_y_b,
            sprite_enable => sprite_enable_b
        );

    check : process
    begin
        wait for 1 ns;

        assert sprite_x_a = to_unsigned(304, sprite_x_a'length)
            report "FAIL: default sprite_x expected 304, got " & integer'image(to_integer(sprite_x_a))
            severity error;
        assert sprite_y_a = to_unsigned(224, sprite_y_a'length)
            report "FAIL: default sprite_y expected 224, got " & integer'image(to_integer(sprite_y_a))
            severity error;
        assert sprite_enable_a = '1'
            report "FAIL: default sprite_enable expected '1'"
            severity error;

        assert sprite_x_b = to_unsigned(4, sprite_x_b'length)
            report "FAIL: custom sprite_x expected 4, got " & integer'image(to_integer(sprite_x_b))
            severity error;
        assert sprite_y_b = to_unsigned(2, sprite_y_b'length)
            report "FAIL: custom sprite_y expected 2, got " & integer'image(to_integer(sprite_y_b))
            severity error;
        assert sprite_enable_b = '1'
            report "FAIL: custom sprite_enable expected '1'"
            severity error;

        report "PASS: sprite_controller verified - centering formula correct for two generic combinations, sprite_enable always '1'"
            severity note;

        wait;
    end process check;

end architecture sim;

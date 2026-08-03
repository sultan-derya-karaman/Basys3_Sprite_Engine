--------------------------------------------------------------------------------
-- collision_detector_tb
--
-- Self-checking testbench for collision_detector. Sweeps sprite2 across a
-- range of positions relative to a fixed sprite1 (covering fully separated,
-- adjacent/touching, partially overlapping, and identical positions), and
-- checks the AABB overlap result against an independently-computed
-- reference (not copied from the RTL). Also checks the enable gating.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity collision_detector_tb is
end entity collision_detector_tb;

architecture sim of collision_detector_tb is

    constant c_SPRITE_SIZE : natural := 4;
    constant c_SPRITE1_X   : natural := 20;
    constant c_SPRITE1_Y   : natural := 20;
    constant c_SWEEP       : integer := 6;  -- sweep sprite2 +-6 around sprite1 on each axis

    signal sprite1_x      : unsigned(9 downto 0) := to_unsigned(c_SPRITE1_X, 10);
    signal sprite1_y      : unsigned(9 downto 0) := to_unsigned(c_SPRITE1_Y, 10);
    signal sprite1_enable : std_logic := '1';
    signal sprite2_x      : unsigned(9 downto 0) := (others => '0');
    signal sprite2_y      : unsigned(9 downto 0) := (others => '0');
    signal sprite2_enable : std_logic := '1';
    signal collision      : std_logic;

begin

    dut : entity work.collision_detector
        generic map (
            g_SPRITE_SIZE => c_SPRITE_SIZE
        )
        port map (
            sprite1_x_i      => sprite1_x,
            sprite1_y_i      => sprite1_y,
            sprite1_enable_i => sprite1_enable,
            sprite2_x_i      => sprite2_x,
            sprite2_y_i      => sprite2_y,
            sprite2_enable_i => sprite2_enable,
            collision_o      => collision
        );

    stimulus : process
        variable expected : std_logic;
    begin
        -- Exhaustive sweep over relative positions, both sprites enabled
        sprite1_enable <= '1';
        sprite2_enable <= '1';

        for dy in -c_SWEEP to c_SWEEP loop
            for dx in -c_SWEEP to c_SWEEP loop
                sprite2_x <= to_unsigned(c_SPRITE1_X + dx, sprite2_x'length);
                sprite2_y <= to_unsigned(c_SPRITE1_Y + dy, sprite2_y'length);
                wait for 1 ns;

                if (c_SPRITE1_X < c_SPRITE1_X + dx + c_SPRITE_SIZE) and
                   (c_SPRITE1_X + dx < c_SPRITE1_X + c_SPRITE_SIZE) and
                   (c_SPRITE1_Y < c_SPRITE1_Y + dy + c_SPRITE_SIZE) and
                   (c_SPRITE1_Y + dy < c_SPRITE1_Y + c_SPRITE_SIZE) then
                    expected := '1';
                else
                    expected := '0';
                end if;

                assert collision = expected
                    report "FAIL: collision mismatch at dx=" & integer'image(dx) &
                           " dy=" & integer'image(dy) & " - expected " &
                           std_logic'image(expected) & " got " & std_logic'image(collision)
                    severity error;
            end loop;
        end loop;

        -- Enable gating: identical (fully overlapping) position, but one or
        -- both sprites disabled must force collision = '0'
        sprite2_x <= to_unsigned(c_SPRITE1_X, sprite2_x'length);
        sprite2_y <= to_unsigned(c_SPRITE1_Y, sprite2_y'length);

        sprite1_enable <= '0'; sprite2_enable <= '1';
        wait for 1 ns;
        assert collision = '0'
            report "FAIL: collision should be '0' when sprite1 disabled" severity error;

        sprite1_enable <= '1'; sprite2_enable <= '0';
        wait for 1 ns;
        assert collision = '0'
            report "FAIL: collision should be '0' when sprite2 disabled" severity error;

        sprite1_enable <= '0'; sprite2_enable <= '0';
        wait for 1 ns;
        assert collision = '0'
            report "FAIL: collision should be '0' when both disabled" severity error;

        sprite1_enable <= '1'; sprite2_enable <= '1';
        wait for 1 ns;
        assert collision = '1'
            report "FAIL: collision should be '1' when both enabled and fully overlapping" severity error;

        report "PASS: collision_detector verified exhaustively over +-" & integer'image(c_SWEEP) &
               " relative offsets on both axes, plus enable gating"
            severity note;

        wait;
    end process stimulus;

end architecture sim;

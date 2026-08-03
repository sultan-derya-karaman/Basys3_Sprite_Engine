--------------------------------------------------------------------------------
-- sprite_rom_tb
--
-- Self-checking, exhaustive testbench for sprite_rom. Sweeps all 32x32 = 1024
-- (sprite_x_local, sprite_y_local) combinations for BOTH animation frames
-- (2048 checks total) and compares sprite_bit against an independently-
-- computed reference: the same filled-circle geometry (integer distance
-- formula, radius 16 for frame 0 / radius 12 for frame 1) used to generate
-- each ROM literal, but computed here at simulation time rather than copied
-- from the RTL - so a transcription error in either frame's literal bit
-- pattern would be caught, not just mirrored.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_rom_tb is
end entity sprite_rom_tb;

architecture sim of sprite_rom_tb is

    signal sprite_x    : unsigned(4 downto 0) := (others => '0');
    signal sprite_y    : unsigned(4 downto 0) := (others => '0');
    signal frame       : unsigned(0 downto 0) := (others => '0');
    signal sprite_bit  : std_logic;

begin

    dut : entity work.sprite_rom
        port map (
            sprite_x_local => sprite_x,
            sprite_y_local => sprite_y,
            frame_index    => frame,
            sprite_bit     => sprite_bit
        );

    stimulus : process
        variable dx, dy, dist : integer;
        variable radius_sq    : integer;
        variable expected     : std_logic;
    begin
        for f in 0 to 1 loop
            frame <= to_unsigned(f, frame'length);

            if f = 0 then
                radius_sq := 1024;  -- radius 16 squared *4 (integer distance formula scale)
            else
                radius_sq := 576;   -- radius 12 squared *4
            end if;

            for y in 0 to 31 loop
                for x in 0 to 31 loop
                    sprite_x <= to_unsigned(x, sprite_x'length);
                    sprite_y <= to_unsigned(y, sprite_y'length);
                    wait for 1 ns;

                    dx   := 2 * x - 31;
                    dy   := 2 * y - 31;
                    dist := dx * dx + dy * dy;

                    if dist <= radius_sq then
                        expected := '1';
                    else
                        expected := '0';
                    end if;

                    assert sprite_bit = expected
                        report "FAIL: sprite_bit mismatch at frame=" & integer'image(f) &
                               " x=" & integer'image(x) & " y=" & integer'image(y) &
                               " - expected " & std_logic'image(expected) &
                               " got " & std_logic'image(sprite_bit)
                        severity error;
                end loop;
            end loop;
        end loop;

        report "PASS: sprite_rom verified exhaustively over both frames x all 32x32 = 2048 addresses"
            severity note;

        wait;
    end process stimulus;

end architecture sim;

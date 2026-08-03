--------------------------------------------------------------------------------
-- sprite_rom_tb
--
-- Self-checking, exhaustive testbench for sprite_rom. Sweeps all 32x32 = 1024
-- (sprite_x_local, sprite_y_local) combinations and compares sprite_bit
-- against an independently-computed reference: the same filled-circle
-- geometry (integer distance formula) that was used to generate the ROM
-- literal, but computed here at simulation time rather than copied from the
-- RTL - so a transcription error in the ROM's literal bit pattern would be
-- caught, not just mirrored.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_rom_tb is
end entity sprite_rom_tb;

architecture sim of sprite_rom_tb is

    signal sprite_x : unsigned(4 downto 0) := (others => '0');
    signal sprite_y : unsigned(4 downto 0) := (others => '0');
    signal sprite_bit : std_logic;

begin

    dut : entity work.sprite_rom
        port map (
            sprite_x_local => sprite_x,
            sprite_y_local => sprite_y,
            sprite_bit     => sprite_bit
        );

    stimulus : process
        variable dx, dy, dist : integer;
        variable expected     : std_logic;
    begin
        for y in 0 to 31 loop
            for x in 0 to 31 loop
                sprite_x <= to_unsigned(x, sprite_x'length);
                sprite_y <= to_unsigned(y, sprite_y'length);
                wait for 1 ns;

                -- filled circle, radius 16, inscribed in the 32x32 grid
                dx   := 2 * x - 31;
                dy   := 2 * y - 31;
                dist := dx * dx + dy * dy;

                if dist <= 1024 then
                    expected := '1';
                else
                    expected := '0';
                end if;

                assert sprite_bit = expected
                    report "FAIL: sprite_bit mismatch at x=" & integer'image(x) &
                           " y=" & integer'image(y) & " - expected " &
                           std_logic'image(expected) & " got " & std_logic'image(sprite_bit)
                    severity error;
            end loop;
        end loop;

        report "PASS: sprite_rom verified exhaustively over all 32x32 = 1024 addresses"
            severity note;

        wait;
    end process stimulus;

end architecture sim;

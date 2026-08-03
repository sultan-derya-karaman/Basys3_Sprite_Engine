--------------------------------------------------------------------------------
-- pixel_generator_tb
--
-- Self-checking, exhaustive testbench for pixel_generator. Uses a small
-- synthetic screen (8x6) and square size (2x2) so every (pixel_x, pixel_y,
-- video_on) combination can be swept - not just a few sample points.
--
-- Purely combinational DUT, so no clock is needed to drive it; stimulus
-- changes and a short settle delay are enough.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pixel_generator_tb is
end entity pixel_generator_tb;

architecture sim of pixel_generator_tb is

    constant c_H_VISIBLE   : natural := 8;
    constant c_V_VISIBLE   : natural := 6;
    constant c_SQUARE_SIZE : natural := 2;

    -- must match the DUT's own derivation of the square bounds
    constant c_SQUARE_LEFT   : natural := (c_H_VISIBLE - c_SQUARE_SIZE) / 2;  -- 3
    constant c_SQUARE_RIGHT  : natural := c_SQUARE_LEFT + c_SQUARE_SIZE - 1;  -- 4
    constant c_SQUARE_TOP    : natural := (c_V_VISIBLE - c_SQUARE_SIZE) / 2;  -- 2
    constant c_SQUARE_BOTTOM : natural := c_SQUARE_TOP + c_SQUARE_SIZE - 1;   -- 3

    signal pixel_x    : unsigned(9 downto 0) := (others => '0');
    signal pixel_y    : unsigned(9 downto 0) := (others => '0');
    signal video_on   : std_logic := '0';
    signal red        : std_logic_vector(3 downto 0);
    signal green      : std_logic_vector(3 downto 0);
    signal blue       : std_logic_vector(3 downto 0);

begin

    dut : entity work.pixel_generator
        generic map (
            g_H_VISIBLE   => c_H_VISIBLE,
            g_V_VISIBLE   => c_V_VISIBLE,
            g_SQUARE_SIZE => c_SQUARE_SIZE
        )
        port map (
            pixel_x_i  => pixel_x,
            pixel_y_i  => pixel_y,
            video_on_i => video_on,
            red_o      => red,
            green_o    => green,
            blue_o     => blue
        );

    stimulus : process
        variable expect_white : boolean;
    begin
        for vo in 0 to 1 loop
            if vo = 0 then
                video_on <= '0';
            else
                video_on <= '1';
            end if;

            for y in 0 to c_V_VISIBLE - 1 loop
                for x in 0 to c_H_VISIBLE - 1 loop
                    pixel_x <= to_unsigned(x, pixel_x'length);
                    pixel_y <= to_unsigned(y, pixel_y'length);
                    wait for 1 ns;

                    expect_white := (vo = 1) and
                                     (x >= c_SQUARE_LEFT and x <= c_SQUARE_RIGHT) and
                                     (y >= c_SQUARE_TOP and y <= c_SQUARE_BOTTOM);

                    if expect_white then
                        assert (red = "1111" and green = "1111" and blue = "1111")
                            report "FAIL: expected white at x=" & integer'image(x) &
                                   " y=" & integer'image(y) & " video_on=" & integer'image(vo)
                            severity error;
                    else
                        assert (red = "0000" and green = "0000" and blue = "0000")
                            report "FAIL: expected black at x=" & integer'image(x) &
                                   " y=" & integer'image(y) & " video_on=" & integer'image(vo)
                            severity error;
                    end if;
                end loop;
            end loop;
        end loop;

        report "PASS: pixel_generator verified exhaustively over " &
               integer'image(c_H_VISIBLE) & "x" & integer'image(c_V_VISIBLE) &
               " screen x 2 video_on states (square at x=[" &
               integer'image(c_SQUARE_LEFT) & "," & integer'image(c_SQUARE_RIGHT) & "] y=[" &
               integer'image(c_SQUARE_TOP) & "," & integer'image(c_SQUARE_BOTTOM) & "])"
            severity note;

        wait;
    end process stimulus;

end architecture sim;

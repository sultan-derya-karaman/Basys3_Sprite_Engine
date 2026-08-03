--------------------------------------------------------------------------------
-- sprite_renderer_tb
--
-- Self-checking, exhaustive testbench for sprite_renderer. Since Checkpoint 5,
-- sprite position/enable are inputs (sprite_x_i/sprite_y_i/sprite_enable_i)
-- rather than generics derived from screen size, so this testbench drives
-- them directly - it plays the role sprite_controller would play in the
-- real design, without depending on it.
--
-- sprite_renderer instantiates the real sprite_rom (the filled-circle
-- bitmap from Checkpoint 3), so the expected-color model here reproduces
-- that same geometry independently (as sprite_rom_tb does), applied at the
-- local coordinates the renderer is expected to compute.
--
-- Three phases:
--   1. Exhaustive sweep over a small synthetic 40x36 screen x 2 video_on
--      states, with sprite_enable_i = '1', frame_index_i = 0 (default, via
--      the entity's own default value - left unconnected here on purpose,
--      to confirm the default itself is correct), sprite at (4, 2).
--   2. Spot check: with sprite_enable_i = '0', output must be black even at
--      a pixel that would otherwise be a lit sprite pixel.
--   3. Spot check: frame_index_i = 1 at a pixel that's lit in frame 0 (the
--      radius-16 circle) but not in frame 1 (radius-12) - confirms
--      sprite_renderer actually forwards frame_index_i to sprite_rom,
--      rather than e.g. leaving it disconnected internally.
--   4. Spot check (Checkpoint 11): with sprite 1 disabled, sprite 2 enabled
--      at sprite 1's old position - confirms sprite 2's own rendering path
--      (a second sprite_instance) works independently, and the OR
--      combining logic passes it through. Then both enabled simultaneously
--      at the same overlapping position - confirms OR doesn't break when
--      both are lit at once.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_renderer_tb is
end entity sprite_renderer_tb;

architecture sim of sprite_renderer_tb is

    constant c_H_VISIBLE   : natural := 40;
    constant c_V_VISIBLE   : natural := 36;
    constant c_SPRITE_SIZE : natural := 32;

    constant c_SPRITE_LEFT : natural := (c_H_VISIBLE - c_SPRITE_SIZE) / 2;  -- 4
    constant c_SPRITE_TOP  : natural := (c_V_VISIBLE - c_SPRITE_SIZE) / 2;  -- 2

    signal pixel_x       : unsigned(9 downto 0) := (others => '0');
    signal pixel_y       : unsigned(9 downto 0) := (others => '0');
    signal video_on      : std_logic := '0';
    signal sprite_x      : unsigned(9 downto 0) := to_unsigned(c_SPRITE_LEFT, 10);
    signal sprite_y      : unsigned(9 downto 0) := to_unsigned(c_SPRITE_TOP, 10);
    signal sprite_enable : std_logic := '1';
    signal sprite2_x      : unsigned(9 downto 0) := (others => '0');
    signal sprite2_y      : unsigned(9 downto 0) := (others => '0');
    signal sprite2_enable : std_logic := '0';
    signal red           : std_logic_vector(3 downto 0);
    signal green         : std_logic_vector(3 downto 0);
    signal blue          : std_logic_vector(3 downto 0);

    -- second instance, frame_index_i explicitly held at '1' - for Phase 3 only
    signal red_f1, green_f1, blue_f1 : std_logic_vector(3 downto 0);

begin

    dut : entity work.sprite_renderer
        generic map (
            g_SPRITE_SIZE => c_SPRITE_SIZE
        )
        port map (
            pixel_x_i       => pixel_x,
            pixel_y_i       => pixel_y,
            video_on_i      => video_on,
            sprite_x_i      => sprite_x,
            sprite_y_i      => sprite_y,
            sprite_enable_i => sprite_enable,
            -- frame_index_i intentionally left unconnected here, so phases 1-2
            -- test the entity's own default value, not a testbench-driven one
            sprite2_x_i      => sprite2_x,
            sprite2_y_i      => sprite2_y,
            sprite2_enable_i => sprite2_enable,
            red_o           => red,
            green_o         => green,
            blue_o          => blue
        );

    dut_frame1 : entity work.sprite_renderer
        generic map (
            g_SPRITE_SIZE => c_SPRITE_SIZE
        )
        port map (
            pixel_x_i       => pixel_x,
            pixel_y_i       => pixel_y,
            video_on_i      => video_on,
            sprite_x_i      => sprite_x,
            sprite_y_i      => sprite_y,
            sprite_enable_i => sprite_enable,
            frame_index_i   => "1",
            red_o           => red_f1,
            green_o         => green_f1,
            blue_o          => blue_f1
        );

    stimulus : process
        variable in_sprite     : boolean;
        variable local_x       : integer;
        variable local_y       : integer;
        variable dx, dy, dist  : integer;
        variable rom_bit       : std_logic;
        variable expect_white  : boolean;
    begin
        -- Phase 1: exhaustive sweep, sprite_enable_i held '1' at (c_SPRITE_LEFT, c_SPRITE_TOP)
        sprite_enable <= '1';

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

                    in_sprite := (x >= c_SPRITE_LEFT and x < c_SPRITE_LEFT + c_SPRITE_SIZE) and
                                 (y >= c_SPRITE_TOP and y < c_SPRITE_TOP + c_SPRITE_SIZE);

                    if in_sprite then
                        local_x := x - c_SPRITE_LEFT;
                        local_y := y - c_SPRITE_TOP;
                        -- same filled-circle geometry as sprite_rom's ROM content
                        dx   := 2 * local_x - 31;
                        dy   := 2 * local_y - 31;
                        dist := dx * dx + dy * dy;
                        if dist <= 1024 then
                            rom_bit := '1';
                        else
                            rom_bit := '0';
                        end if;
                    else
                        rom_bit := '0';
                    end if;

                    expect_white := (vo = 1) and in_sprite and (rom_bit = '1');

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

        -- Phase 2: sprite_enable_i = '0' must force black even at a pixel that
        -- would otherwise be a lit sprite pixel (center of the sprite, video_on = '1')
        video_on      <= '1';
        sprite_enable <= '0';
        pixel_x       <= to_unsigned(c_SPRITE_LEFT + c_SPRITE_SIZE / 2, pixel_x'length);
        pixel_y       <= to_unsigned(c_SPRITE_TOP + c_SPRITE_SIZE / 2, pixel_y'length);
        wait for 1 ns;

        assert (red = "0000" and green = "0000" and blue = "0000")
            report "FAIL: sprite_enable_i = '0' did not force black at the sprite center"
            severity error;

        -- Phase 3: frame_index_i = 1 - local (2, 15) is lit in frame 0
        -- (radius 16: dist=730 <= 1024) but not in frame 1 (radius 12:
        -- 730 > 576). Both DUT instances see the same pixel_x/pixel_y and
        -- sprite_x/sprite_y/sprite_enable; only frame_index_i differs.
        sprite_enable <= '1';
        video_on      <= '1';
        pixel_x       <= to_unsigned(c_SPRITE_LEFT + 2, pixel_x'length);
        pixel_y       <= to_unsigned(c_SPRITE_TOP + 15, pixel_y'length);
        wait for 1 ns;

        assert (red = "1111" and green = "1111" and blue = "1111")
            report "FAIL: expected white on the default (frame 0) instance at local (2,15)"
            severity error;
        assert (red_f1 = "0000" and green_f1 = "0000" and blue_f1 = "0000")
            report "FAIL: expected black on the frame_index_i=1 instance at local (2,15) - frame_index_i not reaching sprite_rom?"
            severity error;

        -- Phase 4: sprite 2 rendering path, independent of sprite 1, and OR combining
        pixel_x       <= to_unsigned(c_SPRITE_LEFT + c_SPRITE_SIZE / 2, pixel_x'length);
        pixel_y       <= to_unsigned(c_SPRITE_TOP + c_SPRITE_SIZE / 2, pixel_y'length);
        video_on      <= '1';

        sprite_enable  <= '0';  -- sprite 1 off
        sprite2_enable <= '1';  -- sprite 2 on, at sprite 1's old position
        sprite2_x      <= to_unsigned(c_SPRITE_LEFT, sprite2_x'length);
        sprite2_y      <= to_unsigned(c_SPRITE_TOP, sprite2_y'length);
        wait for 1 ns;

        assert (red = "1111" and green = "1111" and blue = "1111")
            report "FAIL: sprite 2 alone did not render white at its center - sprite 2 rendering path broken"
            severity error;

        sprite_enable <= '1';  -- both on, same overlapping position
        wait for 1 ns;

        assert (red = "1111" and green = "1111" and blue = "1111")
            report "FAIL: both sprites lit simultaneously did not render white - OR combining broken"
            severity error;

        report "PASS: sprite_renderer verified exhaustively over " &
               integer'image(c_H_VISIBLE) & "x" & integer'image(c_V_VISIBLE) &
               " screen x 2 video_on states (sprite at x=[" &
               integer'image(c_SPRITE_LEFT) & "," & integer'image(c_SPRITE_LEFT + c_SPRITE_SIZE - 1) &
               "] y=[" & integer'image(c_SPRITE_TOP) & "," & integer'image(c_SPRITE_TOP + c_SPRITE_SIZE - 1) &
               "]) plus sprite_enable_i gating, frame_index_i pass-through, and sprite 2 rendering/OR-combining"
            severity note;

        wait;
    end process stimulus;

end architecture sim;

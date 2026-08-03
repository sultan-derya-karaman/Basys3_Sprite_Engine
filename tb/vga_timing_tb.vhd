--------------------------------------------------------------------------------
-- vga_timing_tb
--
-- Self-checking testbench for vga_timing. Uses small synthetic timing
-- generics (not the real 640x480 values) so two full frames simulate almost
-- instantly, while still exercising every state the RTL can be in: sync
-- pulse windows, front/back porch, visible area, and frame wrap.
--
-- A golden reference model (identical counting logic, written independently
-- in this testbench) runs alongside the DUT; a checker process compares
-- DUT outputs against values derived from the reference counters every
-- cycle, sampled at falling_edge(clk) to stay clear of the DUT's own
-- rising-edge delta-cycle updates.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_timing_tb is
end entity vga_timing_tb;

architecture sim of vga_timing_tb is

    constant c_CLK_PERIOD : time := 10 ns;

    constant c_H_VISIBLE : natural := 4;
    constant c_H_FRONT   : natural := 2;
    constant c_H_SYNC    : natural := 2;
    constant c_H_BACK    : natural := 2;
    constant c_V_VISIBLE : natural := 3;
    constant c_V_FRONT   : natural := 1;
    constant c_V_SYNC    : natural := 1;
    constant c_V_BACK    : natural := 1;

    constant c_H_TOTAL : natural := c_H_VISIBLE + c_H_FRONT + c_H_SYNC + c_H_BACK;  -- 10
    constant c_V_TOTAL : natural := c_V_VISIBLE + c_V_FRONT + c_V_SYNC + c_V_BACK;  -- 6

    constant c_NUM_FRAMES_TO_CHECK : positive := 2;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal hsync     : std_logic;
    signal vsync     : std_logic;
    signal video_on  : std_logic;
    signal pixel_x   : unsigned(9 downto 0);
    signal pixel_y   : unsigned(9 downto 0);
    signal sim_done  : boolean := false;

    -- golden reference model, mirrors the DUT's counting logic
    signal ref_h : natural range 0 to c_H_TOTAL - 1 := 0;
    signal ref_v : natural range 0 to c_V_TOTAL - 1 := 0;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.vga_timing
        generic map (
            g_H_VISIBLE => c_H_VISIBLE,
            g_H_FRONT   => c_H_FRONT,
            g_H_SYNC    => c_H_SYNC,
            g_H_BACK    => c_H_BACK,
            g_V_VISIBLE => c_V_VISIBLE,
            g_V_FRONT   => c_V_FRONT,
            g_V_SYNC    => c_V_SYNC,
            g_V_BACK    => c_V_BACK
        )
        port map (
            clk_i      => clk,
            rst_i      => rst,
            hsync_o    => hsync,
            vsync_o    => vsync,
            video_on_o => video_on,
            pixel_x_o  => pixel_x,
            pixel_y_o  => pixel_y
        );

    reference_model : process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                ref_h <= 0;
                ref_v <= 0;
            elsif ref_h = c_H_TOTAL - 1 then
                ref_h <= 0;
                if ref_v = c_V_TOTAL - 1 then
                    ref_v <= 0;
                else
                    ref_v <= ref_v + 1;
                end if;
            else
                ref_h <= ref_h + 1;
            end if;
        end if;
    end process reference_model;

    reset_gen : process
    begin
        rst <= '1';
        wait for c_CLK_PERIOD * 3;
        wait until rising_edge(clk);
        rst <= '0';
        wait;
    end process reset_gen;

    watchdog : process
    begin
        wait for c_CLK_PERIOD * (c_H_TOTAL * c_V_TOTAL * c_NUM_FRAMES_TO_CHECK + 50);
        assert sim_done
            report "FAIL: watchdog timeout - checker never completed"
            severity failure;
        wait;
    end process watchdog;

    checker : process
        variable exp_hsync : std_logic;
        variable exp_vsync : std_logic;
        variable exp_video : std_logic;
    begin
        wait for c_CLK_PERIOD * 5;  -- clear of reset release

        for i in 1 to c_H_TOTAL * c_V_TOTAL * c_NUM_FRAMES_TO_CHECK loop
            wait until falling_edge(clk);

            assert to_integer(pixel_x) = ref_h
                report "FAIL: pixel_x mismatch at cycle " & integer'image(i)
                severity error;
            assert to_integer(pixel_y) = ref_v
                report "FAIL: pixel_y mismatch at cycle " & integer'image(i)
                severity error;

            if (ref_h >= c_H_VISIBLE + c_H_FRONT) and (ref_h <= c_H_VISIBLE + c_H_FRONT + c_H_SYNC - 1) then
                exp_hsync := '0';
            else
                exp_hsync := '1';
            end if;
            assert hsync = exp_hsync
                report "FAIL: hsync mismatch at cycle " & integer'image(i)
                severity error;

            if (ref_v >= c_V_VISIBLE + c_V_FRONT) and (ref_v <= c_V_VISIBLE + c_V_FRONT + c_V_SYNC - 1) then
                exp_vsync := '0';
            else
                exp_vsync := '1';
            end if;
            assert vsync = exp_vsync
                report "FAIL: vsync mismatch at cycle " & integer'image(i)
                severity error;

            if (ref_h < c_H_VISIBLE) and (ref_v < c_V_VISIBLE) then
                exp_video := '1';
            else
                exp_video := '0';
            end if;
            assert video_on = exp_video
                report "FAIL: video_on mismatch at cycle " & integer'image(i)
                severity error;
        end loop;

        report "PASS: vga_timing verified for " & integer'image(c_NUM_FRAMES_TO_CHECK) &
               " full frames (" & integer'image(c_H_TOTAL) & "x" & integer'image(c_V_TOTAL) &
               " synthetic timing)"
            severity note;

        sim_done <= true;
        wait;
    end process checker;

end architecture sim;

--------------------------------------------------------------------------------
-- seven_seg_driver_tb
--
-- Self-checking testbench for seven_seg_driver. Uses a tiny g_REFRESH_DIV so
-- a full 4-digit multiplex cycle completes in a handful of clocks.
--
-- Checks, for a value whose four nibbles are all different (0x1234):
--   * exactly one anode is low at any time (one-hot-low, no ghosting)
--   * the digits are visited in order AN0, AN1, AN2, AN3 and then wrap
--   * each lit digit shows the segment pattern for ITS OWN nibble, which
--     verifies the nibble mux, the hex decode, and the active-low
--     inversion together
-- The expected segment patterns are written out independently here rather
-- than imported from the RTL's table, so a wrong entry in that table would
-- be caught rather than mirrored.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seven_seg_driver_tb is
end entity seven_seg_driver_tb;

architecture sim of seven_seg_driver_tb is

    constant c_CLK_PERIOD  : time     := 10 ns;
    constant c_REFRESH_DIV : positive := 4;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal value : unsigned(15 downto 0) := (others => '0');
    signal seg   : std_logic_vector(6 downto 0);
    signal an    : std_logic_vector(3 downto 0);
    signal sim_done : boolean := false;

    -- Independent reference: active-high a,b,c,d,e,f,g
    type t_ref_map is array (0 to 15) of std_logic_vector(0 to 6);
    constant c_REF : t_ref_map := (
        0  => "1111110", 1  => "0110000", 2  => "1101101", 3  => "1111001",
        4  => "0110011", 5  => "1011011", 6  => "1011111", 7  => "1110000",
        8  => "1111111", 9  => "1111011", 10 => "1110111", 11 => "0011111",
        12 => "1001110", 13 => "0111101", 14 => "1001111", 15 => "1000111"
    );

    -- Reference converted to the active-low, bit0=segment-a form of seg_o
    function expected_seg (nibble : natural) return std_logic_vector is
        variable r : std_logic_vector(6 downto 0);
    begin
        for i in 0 to 6 loop
            r(i) := not c_REF(nibble)(i);
        end loop;
        return r;
    end function expected_seg;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.seven_seg_driver
        generic map (
            g_REFRESH_DIV => c_REFRESH_DIV
        )
        port map (
            clk_i   => clk,
            rst_i   => rst,
            value_i => value,
            seg_o   => seg,
            an_o    => an
        );

    watchdog : process
    begin
        wait for 5000 ns;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        -- nibbles of 0x1234, indexed by digit position (0 = rightmost)
        type t_nib is array (0 to 3) of natural;
        constant c_NIB : t_nib := (0 => 4, 1 => 3, 2 => 2, 3 => 1);

        variable seen        : std_logic_vector(3 downto 0) := (others => '0');
        variable digit       : integer;
        variable low_count   : natural;
        variable prev_digit  : integer := -1;
        variable transitions : natural := 0;
    begin
        value <= x"1234";
        rst   <= '1';
        wait for c_CLK_PERIOD * 3;
        wait until rising_edge(clk);
        rst <= '0';

        -- Walk several full refresh cycles, sampling mid-clock
        for k in 1 to 4 * c_REFRESH_DIV * 5 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            -- exactly one anode low
            low_count := 0;
            digit     := -1;
            for i in 0 to 3 loop
                if an(i) = '0' then
                    low_count := low_count + 1;
                    digit     := i;
                end if;
            end loop;
            assert low_count = 1
                report "FAIL: expected exactly one active (low) anode, got " &
                       integer'image(low_count)
                severity error;

            -- the lit digit must show its own nibble
            assert seg = expected_seg(c_NIB(digit))
                report "FAIL: digit " & integer'image(digit) &
                       " shows the wrong segment pattern for nibble " &
                       integer'image(c_NIB(digit))
                severity error;

            seen(digit) := '1';

            -- digits must advance in order 0,1,2,3,0,...
            if digit /= prev_digit then
                if prev_digit >= 0 then
                    transitions := transitions + 1;
                    assert digit = (prev_digit + 1) mod 4
                        report "FAIL: digit order broken - went from " &
                               integer'image(prev_digit) & " to " & integer'image(digit)
                        severity error;
                end if;
                prev_digit := digit;
            end if;
        end loop;

        assert seen = "1111"
            report "FAIL: not every digit was lit during the sweep" severity error;
        assert transitions >= 4
            report "FAIL: fewer than one full 4-digit refresh cycle observed" severity error;

        report "PASS: seven_seg_driver verified - one-hot-low anodes, digits scan in order and wrap, and each digit decodes its own nibble (active-low segments)"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

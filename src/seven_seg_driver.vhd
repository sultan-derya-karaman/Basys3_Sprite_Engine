--------------------------------------------------------------------------------
-- seven_seg_driver
--
-- Drives the Basys3's 4-digit multiplexed seven-segment display, showing a
-- 16-bit value as 4 hex digits (digit 0 = rightmost = least-significant
-- nibble). Both the segment cathodes and the digit anodes are active-LOW on
-- this board, which is handled here so callers deal only in plain values.
--
-- Only one digit is lit at a time; g_REFRESH_DIV sets how long each digit
-- stays lit. The default (100,000 clocks = 1 ms @ 100 MHz) gives a 250 Hz
-- full-display refresh - far above the flicker threshold. Reuses
-- clock_divider for that timebase.
--
-- Hex rather than decimal: a binary-to-BCD conversion would add real
-- complexity for no benefit here, and scores 0-9 read identically either
-- way.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seven_seg_driver is
    generic (
        g_REFRESH_DIV : positive := 100_000   -- clk cycles each digit stays lit
    );
    port (
        clk_i   : in  std_logic := '0';
        rst_i   : in  std_logic := '0';                     -- synchronous, active-high
        value_i : in  unsigned(15 downto 0) := (others => '0');
        seg_o   : out std_logic_vector(6 downto 0);          -- active-low; bit 0 = segment a
        an_o    : out std_logic_vector(3 downto 0)           -- active-low digit enables
    );
end entity seven_seg_driver;

architecture rtl of seven_seg_driver is

    -- Active-high segment patterns, written a,b,c,d,e,f,g left to right so
    -- the literals read in the conventional segment order.
    type t_seg_map is array (0 to 15) of std_logic_vector(0 to 6);
    constant c_HEX_TO_SEG : t_seg_map := (
        0  => "1111110",   -- 0
        1  => "0110000",   -- 1
        2  => "1101101",   -- 2
        3  => "1111001",   -- 3
        4  => "0110011",   -- 4
        5  => "1011011",   -- 5
        6  => "1011111",   -- 6
        7  => "1110000",   -- 7
        8  => "1111111",   -- 8
        9  => "1111011",   -- 9
        10 => "1110111",   -- A
        11 => "0011111",   -- b
        12 => "1001110",   -- C
        13 => "0111101",   -- d
        14 => "1001111",   -- E
        15 => "1000111"    -- F
    );

    signal digit_tick : std_logic;
    signal digit_sel  : unsigned(1 downto 0) := (others => '0');
    signal nibble     : unsigned(3 downto 0);
    signal segs       : std_logic_vector(0 to 6);

begin

    u_refresh_tick : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_REFRESH_DIV
        )
        port map (
            clk_i  => clk_i,
            rst_i  => rst_i,
            tick_o => digit_tick
        );

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                digit_sel <= (others => '0');
            elsif digit_tick = '1' then
                digit_sel <= digit_sel + 1;   -- 2-bit counter wraps 0..3 naturally
            end if;
        end if;
    end process;

    nibble <= value_i(3 downto 0)   when digit_sel = 0 else
              value_i(7 downto 4)   when digit_sel = 1 else
              value_i(11 downto 8)  when digit_sel = 2 else
              value_i(15 downto 12);

    segs <= c_HEX_TO_SEG(to_integer(nibble));

    gen_seg : for i in 0 to 6 generate
        seg_o(i) <= not segs(i);   -- active-low cathodes
    end generate gen_seg;

    an_o <= "1110" when digit_sel = 0 else   -- AN0, rightmost
            "1101" when digit_sel = 1 else
            "1011" when digit_sel = 2 else
            "0111";                          -- AN3, leftmost

end architecture rtl;

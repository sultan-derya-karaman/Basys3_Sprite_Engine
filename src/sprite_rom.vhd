--------------------------------------------------------------------------------
-- sprite_rom
--
-- Holds one 32x32 monochrome sprite bitmap. Addressed only by local sprite
-- coordinates (0..31, 0..31) - knows nothing about screen coordinates, VGA
-- timing, or rendering. Purely combinational lookup, reusable standalone or
-- as a template for future sprite ROMs.
--
-- Bitmap: a filled circle, radius 16, inscribed in the 32x32 grid (generic
-- "ball" shape, useful as-is for Pong-style sprites later).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_rom is
    port (
        sprite_x_local : in  unsigned(4 downto 0);  -- 0..31
        sprite_y_local : in  unsigned(4 downto 0);  -- 0..31
        sprite_bit     : out std_logic               -- '1' = sprite pixel set
    );
end entity sprite_rom;

architecture rtl of sprite_rom is

    type t_sprite_rom is array (0 to 31) of std_logic_vector(0 to 31);

    -- Row index = sprite_y_local, bit index (left to right) = sprite_x_local
    constant c_SPRITE_ROM : t_sprite_rom := (
        "00000000000011111111000000000000",  -- y= 0
        "00000000011111111111111000000000",  -- y= 1
        "00000001111111111111111110000000",  -- y= 2
        "00000011111111111111111111000000",  -- y= 3
        "00000111111111111111111111100000",  -- y= 4
        "00001111111111111111111111110000",  -- y= 5
        "00011111111111111111111111111000",  -- y= 6
        "00111111111111111111111111111100",  -- y= 7
        "00111111111111111111111111111100",  -- y= 8
        "01111111111111111111111111111110",  -- y= 9
        "01111111111111111111111111111110",  -- y=10
        "01111111111111111111111111111110",  -- y=11
        "11111111111111111111111111111111",  -- y=12
        "11111111111111111111111111111111",  -- y=13
        "11111111111111111111111111111111",  -- y=14
        "11111111111111111111111111111111",  -- y=15
        "11111111111111111111111111111111",  -- y=16
        "11111111111111111111111111111111",  -- y=17
        "11111111111111111111111111111111",  -- y=18
        "11111111111111111111111111111111",  -- y=19
        "01111111111111111111111111111110",  -- y=20
        "01111111111111111111111111111110",  -- y=21
        "01111111111111111111111111111110",  -- y=22
        "00111111111111111111111111111100",  -- y=23
        "00111111111111111111111111111100",  -- y=24
        "00011111111111111111111111111000",  -- y=25
        "00001111111111111111111111110000",  -- y=26
        "00000111111111111111111111100000",  -- y=27
        "00000011111111111111111111000000",  -- y=28
        "00000001111111111111111110000000",  -- y=29
        "00000000011111111111111000000000",  -- y=30
        "00000000000011111111000000000000"   -- y=31
    );

begin

    sprite_bit <= c_SPRITE_ROM(to_integer(sprite_y_local))(to_integer(sprite_x_local));

end architecture rtl;

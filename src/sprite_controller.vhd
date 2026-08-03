--------------------------------------------------------------------------------
-- sprite_controller
--
-- Owns the sprite's position and enable state. Since Checkpoint 7, position
-- moves 1 pixel per move_tick in the held direction(s), driven by
-- input_controller (instantiated here), clamped to stay fully inside the
-- visible screen, with simultaneous opposite directions cancelling out and
-- reset_request/rst_i snapping back to the centered start position.
--
-- clk_i/rst_i/btnu_i/btnd_i/btnl_i/btnr_i/btnc_i each carry a default value
-- (originally added so pixel_generator.vhd's Checkpoint 7 instantiation,
-- which didn't mention them, kept elaborating unchanged). Since the
-- architecture update approved after Checkpoint 7, pixel_generator.vhd and
-- basys3_top.vhd now explicitly connect all of these to the real 100 MHz
-- system clock, the synchronized system reset, and the physical Basys3
-- buttons - the defaults are no longer exercised in the real hierarchy,
-- but are harmless to keep (e.g. for a testbench that doesn't need to
-- drive every port explicitly).
--
-- Since Checkpoint 8: also generates frame_index, a free-running 1-bit
-- counter toggled by its own animation tick (independent of movement),
-- looping the sprite through sprite_rom's 2 animation frames automatically.
-- frame_index is a new output; pixel_generator.vhd's existing instantiation
-- doesn't mention it, so it's simply left unconnected there for now (legal
-- for an output port) - same standalone-then-integrate pattern as
-- Checkpoint 7's movement, see docs/checkpoint8.md.
--
-- Since Checkpoint 11: g_START_X/g_START_Y let an instantiation override
-- the rest/reset position away from screen-center - added so sprite_manager
-- can give a second sprite instance a distinct fixed position while reusing
-- this same module unchanged in behavior otherwise. Default is the sentinel
-- -1 ("auto-center"), resolved in the architecture body against
-- g_H_VISIBLE/g_V_VISIBLE/g_SPRITE_SIZE - generic defaults must be globally
-- static and cannot reference another generic, so the center calculation
-- can't live in the generic clause itself; a sentinel resolved via a
-- function in the architecture preserves the exact same auto-center
-- behavior for any instantiation that doesn't override these (e.g.
-- sprite1's) without violating that rule.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_controller is
    generic (
        g_H_VISIBLE           : natural  := 640;
        g_V_VISIBLE           : natural  := 480;
        g_SPRITE_SIZE         : natural  := 32;
        g_START_X             : integer  := -1;  -- -1 = auto-center; >=0 overrides to a fixed absolute position
        g_START_Y             : integer  := -1;
        g_MOVE_TICK_DIV       : positive := 1_000_000;   -- ~10 ms @ 100 MHz per pixel of movement
        g_DEBOUNCE_TICK_DIV   : positive := 100_000;     -- forwarded to input_controller
        g_DEBOUNCE_STABLE_CNT : positive := 3;           -- forwarded to input_controller
        g_ANIM_TICK_DIV       : positive := 50_000_000   -- ~0.5 s @ 100 MHz per animation frame
    );
    port (
        clk_i         : in  std_logic := '0';
        rst_i         : in  std_logic := '0';   -- synchronous, active-high
        btnu_i        : in  std_logic := '0';
        btnd_i        : in  std_logic := '0';
        btnl_i        : in  std_logic := '0';
        btnr_i        : in  std_logic := '0';
        btnc_i        : in  std_logic := '0';
        sprite_x      : out unsigned(9 downto 0);
        sprite_y      : out unsigned(9 downto 0);
        sprite_enable : out std_logic;
        frame_index   : out unsigned(0 downto 0)
    );
end entity sprite_controller;

architecture rtl of sprite_controller is

    -- Resolves the sentinel: -1 auto-centers within (span, size); >=0 is an
    -- explicit absolute override. A plain function on generics/locals, not a
    -- generic default expression, so it stays fully synthesizable.
    function resolve_start (explicit : integer; span : natural; size : natural) return natural is
    begin
        if explicit >= 0 then
            return explicit;
        else
            return (span - size) / 2;
        end if;
    end function resolve_start;

    constant c_START_X : natural := resolve_start(g_START_X, g_H_VISIBLE, g_SPRITE_SIZE);
    constant c_START_Y : natural := resolve_start(g_START_Y, g_V_VISIBLE, g_SPRITE_SIZE);

    constant c_MAX_X   : natural := g_H_VISIBLE - g_SPRITE_SIZE;  -- rightmost legal sprite_x
    constant c_MAX_Y   : natural := g_V_VISIBLE - g_SPRITE_SIZE;  -- bottommost legal sprite_y

    signal move_up, move_down, move_left, move_right, reset_request : std_logic;
    signal move_tick : std_logic;
    signal anim_tick : std_logic;

    signal pos_x        : unsigned(9 downto 0) := to_unsigned(c_START_X, 10);
    signal pos_y        : unsigned(9 downto 0) := to_unsigned(c_START_Y, 10);
    signal frame_index_reg : unsigned(0 downto 0) := (others => '0');

begin

    u_input_controller : entity work.input_controller
        generic map (
            g_DEBOUNCE_TICK_DIV   => g_DEBOUNCE_TICK_DIV,
            g_DEBOUNCE_STABLE_CNT => g_DEBOUNCE_STABLE_CNT
        )
        port map (
            clk_i         => clk_i,
            rst_i         => rst_i,
            btnu_i        => btnu_i,
            btnd_i        => btnd_i,
            btnl_i        => btnl_i,
            btnr_i        => btnr_i,
            btnc_i        => btnc_i,
            move_up       => move_up,
            move_down     => move_down,
            move_left     => move_left,
            move_right    => move_right,
            reset_request => reset_request
        );

    u_move_tick_gen : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_MOVE_TICK_DIV
        )
        port map (
            clk_i  => clk_i,
            rst_i  => rst_i,
            tick_o => move_tick
        );

    u_anim_tick_gen : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_ANIM_TICK_DIV
        )
        port map (
            clk_i  => clk_i,
            rst_i  => rst_i,
            tick_o => anim_tick
        );

    -- Free-running: loops automatically, independent of movement/buttons.
    -- 1-bit counter wraps 0->1->0->... naturally on overflow, exactly
    -- matching sprite_rom's 2 animation frames.
    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                frame_index_reg <= (others => '0');
            elsif anim_tick = '1' then
                frame_index_reg <= frame_index_reg + 1;
            end if;
        end if;
    end process;

    process (clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' or reset_request = '1' then
                pos_x <= to_unsigned(c_START_X, pos_x'length);
                pos_y <= to_unsigned(c_START_Y, pos_y'length);
            elsif move_tick = '1' then
                -- horizontal: simultaneous left+right cancels (neither branch fires)
                if move_left = '1' and move_right = '0' then
                    if pos_x > 0 then
                        pos_x <= pos_x - 1;
                    end if;
                elsif move_right = '1' and move_left = '0' then
                    if pos_x < c_MAX_X then
                        pos_x <= pos_x + 1;
                    end if;
                end if;

                -- vertical: simultaneous up+down cancels (neither branch fires)
                if move_up = '1' and move_down = '0' then
                    if pos_y > 0 then
                        pos_y <= pos_y - 1;
                    end if;
                elsif move_down = '1' and move_up = '0' then
                    if pos_y < c_MAX_Y then
                        pos_y <= pos_y + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    sprite_x      <= pos_x;
    sprite_y      <= pos_y;
    sprite_enable <= '1';
    frame_index   <= frame_index_reg;

end architecture rtl;

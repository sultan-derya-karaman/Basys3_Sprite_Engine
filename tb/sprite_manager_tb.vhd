--------------------------------------------------------------------------------
-- sprite_manager_tb
--
-- sprite_manager is a pure pass-through wrapper around sprite_controller
-- (no logic of its own), so this testbench only confirms the forwarding
-- itself is wired correctly - not a re-verification of movement/animation
-- behavior, which sprite_controller_tb already covers exhaustively.
--
-- Same generics and empirically-verified timing constants as
-- sprite_controller_tb (see its header comment for the cross-process-hop
-- reasoning): g_DEBOUNCE_TICK_DIV=4, g_DEBOUNCE_STABLE_CNT=3,
-- g_MOVE_TICK_DIV=6 -> first move at 190 ns; g_ANIM_TICK_DIV=7 -> first
-- frame toggle at 80 ns. Since sprite_manager adds no registers or logic
-- on this path, identical timing applies unchanged.
--
-- Since Checkpoint 11: also confirms sprite 2 is forwarded correctly -
-- fixed at g_SPRITE2_START_X/Y (overridden here to small test values),
-- enabled, and never moved by BTNR (which is held throughout, to confirm
-- it only affects sprite 1).
--
-- Since Checkpoint 12: also confirms the collision output reflects the
-- real AABB state (collision_detector's own logic is exhaustively verified
-- separately in collision_detector_tb - this just checks the wiring).
-- With sprite1 at (3,2) and sprite2 fixed at (7,5), both size 4: boxes
-- [3,7)x[2,6) and [7,11)x[5,9) touch but don't overlap (collision='0') at
-- reset; after sprite1's first move right to x=4, box [4,8) overlaps
-- [7,11) (collision='1').
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sprite_manager_tb is
end entity sprite_manager_tb;

architecture sim of sprite_manager_tb is

    constant c_CLK_PERIOD   : time := 10 ns;
    constant c_DEBOUNCE_DIV : positive := 4;
    constant c_STABLE_CNT   : positive := 3;
    constant c_MOVE_DIV     : positive := 6;
    constant c_ANIM_DIV     : positive := 7;

    constant c_H_VISIBLE   : natural := 10;
    constant c_V_VISIBLE   : natural := 8;
    constant c_SPRITE_SIZE : natural := 4;
    constant c_START_X     : natural := (c_H_VISIBLE - c_SPRITE_SIZE) / 2;  -- 3
    constant c_START_Y     : natural := (c_V_VISIBLE - c_SPRITE_SIZE) / 2;  -- 2
    constant c_SPRITE2_X   : natural := 7;
    constant c_SPRITE2_Y   : natural := 5;

    constant c_FIRST_MOVE_WAIT : time := 190 ns;  -- empirically verified in sprite_controller_tb
    constant c_FIRST_ANIM_WAIT : time := 80 ns;   -- empirically verified in sprite_controller_tb
    constant c_EPS              : time := 1 ns;

    signal clk    : std_logic := '0';
    signal rst    : std_logic := '1';
    signal btnu, btnd, btnl, btnr, btnc : std_logic := '0';
    signal sprite_x      : unsigned(9 downto 0);
    signal sprite_y      : unsigned(9 downto 0);
    signal sprite_enable : std_logic;
    signal frame_index   : unsigned(0 downto 0);
    signal sprite2_x            : unsigned(9 downto 0);
    signal sprite2_y             : unsigned(9 downto 0);
    signal sprite2_enable        : std_logic;
    signal sprite2_frame_index   : unsigned(0 downto 0);
    signal collision : std_logic;
    signal sim_done : boolean := false;

begin

    clk <= not clk after c_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.sprite_manager
        generic map (
            g_H_VISIBLE           => c_H_VISIBLE,
            g_V_VISIBLE           => c_V_VISIBLE,
            g_SPRITE_SIZE         => c_SPRITE_SIZE,
            g_MOVE_TICK_DIV       => c_MOVE_DIV,
            g_DEBOUNCE_TICK_DIV   => c_DEBOUNCE_DIV,
            g_DEBOUNCE_STABLE_CNT => c_STABLE_CNT,
            g_ANIM_TICK_DIV       => c_ANIM_DIV,
            g_SPRITE2_START_X     => c_SPRITE2_X,
            g_SPRITE2_START_Y     => c_SPRITE2_Y
        )
        port map (
            clk_i         => clk,
            rst_i         => rst,
            btnu_i        => btnu,
            btnd_i        => btnd,
            btnl_i        => btnl,
            btnr_i        => btnr,
            btnc_i        => btnc,
            sprite_x      => sprite_x,
            sprite_y      => sprite_y,
            sprite_enable => sprite_enable,
            frame_index   => frame_index,
            sprite2_x           => sprite2_x,
            sprite2_y           => sprite2_y,
            sprite2_enable      => sprite2_enable,
            sprite2_frame_index => sprite2_frame_index,
            collision           => collision
        );

    watchdog : process
    begin
        wait for 1000 ns;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
    begin
        -- reset, no buttons: confirm initial state is forwarded correctly
        btnr <= '1';  -- pre-assert before reset release, as in sprite_controller_tb
        rst <= '1';
        wait for c_CLK_PERIOD * 5;
        wait until rising_edge(clk);
        rst <= '0';

        wait for c_EPS;
        assert sprite_x = to_unsigned(c_START_X, sprite_x'length)
            report "FAIL: sprite_x not forwarded correctly at reset" severity error;
        assert sprite_y = to_unsigned(c_START_Y, sprite_y'length)
            report "FAIL: sprite_y not forwarded correctly at reset" severity error;
        assert sprite_enable = '1'
            report "FAIL: sprite_enable not forwarded correctly" severity error;
        assert frame_index = to_unsigned(0, frame_index'length)
            report "FAIL: frame_index not forwarded correctly at reset" severity error;

        assert sprite2_x = to_unsigned(c_SPRITE2_X, sprite2_x'length)
            report "FAIL: sprite2_x not fixed at g_SPRITE2_START_X" severity error;
        assert sprite2_y = to_unsigned(c_SPRITE2_Y, sprite2_y'length)
            report "FAIL: sprite2_y not fixed at g_SPRITE2_START_Y" severity error;
        assert sprite2_enable = '1'
            report "FAIL: sprite2_enable expected '1'" severity error;
        assert collision = '0'
            report "FAIL: collision expected '0' at reset (boxes touch but don't overlap)" severity error;

        -- animation forwarded: frame_index toggles on its own schedule (80 ns < 190 ns, checked first)
        wait for c_FIRST_ANIM_WAIT;
        assert frame_index = to_unsigned(1, frame_index'length)
            report "FAIL: frame_index not forwarded correctly through sprite_manager" severity error;

        -- movement forwarded: BTNR held since before reset -> exactly 1 move by 190 ns
        wait for c_FIRST_MOVE_WAIT - c_FIRST_ANIM_WAIT;
        assert sprite_x = to_unsigned(c_START_X + 1, sprite_x'length)
            report "FAIL: movement not forwarded correctly through sprite_manager" severity error;
        assert collision = '1'
            report "FAIL: collision expected '1' after sprite1's first move (boxes now overlap)" severity error;

        -- sprite 2 unaffected by BTNR - still fixed, even after sprite 1 moved
        assert sprite2_x = to_unsigned(c_SPRITE2_X, sprite2_x'length)
            report "FAIL: sprite2_x moved - BTNR should only affect sprite 1" severity error;
        assert sprite2_y = to_unsigned(c_SPRITE2_Y, sprite2_y'length)
            report "FAIL: sprite2_y moved - BTNR should only affect sprite 1" severity error;

        report "PASS: sprite_manager verified - forwards sprite 1's position/enable/frame_index, sprite 2's fixed position/enable, and the collision signal, correctly through the wrapper"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

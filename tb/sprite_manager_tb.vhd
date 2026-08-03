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
-- With sprite1 at (18,2) and sprite2 fixed at (22,2), both size 4: boxes
-- [18,22)x[2,6) and [22,26)x[2,6) touch but don't overlap (collision='0')
-- at reset; after sprite1's first move right to x=19, box [19,23) overlaps
-- [22,26) (collision='1').
--
-- Since Checkpoint 13: also confirms game_over and the movement freeze.
-- The screen is deliberately wide (g_H_VISIBLE=40 -> clamp at x=36) so
-- that when sprite 1 stops moving, it is unambiguously the GAME_OVER
-- button gating doing it and not the boundary clamp. Note movement does
-- not stop instantly: the gated buttons still have to propagate through
-- input_controller's debounce, so a few more moves land after game_over
-- asserts. The freeze check therefore samples the position well past that
-- latency and asserts it no longer changes, rather than pinning an exact
-- stop position.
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

    constant c_H_VISIBLE   : natural := 40;  -- wide: keeps the clamp (x=36) away from the freeze point
    constant c_V_VISIBLE   : natural := 8;
    constant c_SPRITE_SIZE : natural := 4;
    constant c_START_X     : natural := (c_H_VISIBLE - c_SPRITE_SIZE) / 2;  -- 18
    constant c_START_Y     : natural := (c_V_VISIBLE - c_SPRITE_SIZE) / 2;  -- 2
    constant c_SPRITE2_X   : natural := 22;
    constant c_SPRITE2_Y   : natural := 2;

    constant c_FIRST_MOVE_WAIT : time := 190 ns;  -- empirically verified in sprite_controller_tb
    constant c_FIRST_ANIM_WAIT : time := 80 ns;   -- empirically verified in sprite_controller_tb
    constant c_EPS              : time := 1 ns;

    -- game_over asserts one clock edge after collision (empirically verified)
    constant c_GAME_OVER_WAIT : time := 20 ns;
    -- well past the debounce latency that lets a few queued moves land
    constant c_FREEZE_SETTLE  : time := 300 ns;
    -- several move_ticks (60 ns each) of "did it stay put?" observation
    constant c_FREEZE_OBSERVE : time := 180 ns;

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
    signal game_over : std_logic;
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
            collision           => collision,
            game_over           => game_over
        );

    watchdog : process
    begin
        wait for 2000 ns;
        assert sim_done
            report "FAIL: watchdog timeout - stimulus never completed"
            severity failure;
        wait;
    end process watchdog;

    stimulus : process
        variable frozen_x : unsigned(9 downto 0);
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
        assert game_over = '0'
            report "FAIL: game_over expected '0' at reset (should start in PLAYING)" severity error;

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

        -- game_over follows collision one clock edge later
        wait for c_GAME_OVER_WAIT;
        assert game_over = '1'
            report "FAIL: game_over expected '1' shortly after collision" severity error;

        -- Movement freeze: BTNR is still held, but GAME_OVER gates it. Sample
        -- the position once the debounce latency has passed, then confirm it
        -- does not advance over several further move_ticks.
        wait for c_FREEZE_SETTLE;
        frozen_x := sprite_x;

        assert frozen_x < to_unsigned(c_H_VISIBLE - c_SPRITE_SIZE, frozen_x'length)
            report "FAIL: sprite reached the boundary clamp - freeze test is inconclusive"
            severity error;

        wait for c_FREEZE_OBSERVE;
        assert sprite_x = frozen_x
            report "FAIL: sprite 1 kept moving in GAME_OVER - expected frozen at " &
                   integer'image(to_integer(frozen_x)) & ", got " &
                   integer'image(to_integer(sprite_x))
            severity error;

        -- Animation must keep running in GAME_OVER (only movement is disabled)
        assert sprite2_enable = '1'
            report "FAIL: sprite2_enable should be unaffected by GAME_OVER" severity error;

        report "PASS: sprite_manager verified - forwards sprite 1's position/enable/frame_index, sprite 2's fixed position/enable, the collision signal, and game_over; movement freezes in GAME_OVER"
            severity note;

        sim_done <= true;
        wait;
    end process stimulus;

end architecture sim;

--------------------------------------------------------------------------------
-- input_controller
--
-- Reads the five Basys3 buttons and produces clean, debounced, synchronous
-- semantic outputs. Each button is synchronized (2-FF) and then debounced:
-- a level change is only accepted once the synchronized value has stayed
-- stable for g_DEBOUNCE_STABLE_CNT consecutive samples of a shared slow
-- tick (from clock_divider, reused from Checkpoint 0 exactly for this
-- purpose). Board-agnostic - inputs are plain std_logic, not tied to any
-- specific pin; basys3_top (or any board wrapper) maps its named button
-- ports onto these.
--
-- Outputs are levels (asserted while the corresponding button is held), not
-- single-press pulses - the natural fit for continuous movement, which is
-- what these signals exist for.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity input_controller is
    generic (
        g_DEBOUNCE_TICK_DIV   : positive := 100_000;  -- ~1 ms @ 100 MHz; override for simulation
        g_DEBOUNCE_STABLE_CNT : positive := 3         -- consecutive ticks required before accepting a change
    );
    port (
        clk_i         : in  std_logic;
        rst_i         : in  std_logic;   -- synchronous, active-high
        btnu_i        : in  std_logic;
        btnd_i        : in  std_logic;
        btnl_i        : in  std_logic;
        btnr_i        : in  std_logic;
        btnc_i        : in  std_logic;
        move_up       : out std_logic;
        move_down     : out std_logic;
        move_left     : out std_logic;
        move_right    : out std_logic;
        reset_request : out std_logic
    );
end entity input_controller;

architecture rtl of input_controller is

    constant c_NUM_BUTTONS : natural := 5;
    -- index mapping: 0=up, 1=down, 2=left, 3=right, 4=reset (BTNC)

    signal raw_buttons        : std_logic_vector(c_NUM_BUTTONS - 1 downto 0);
    signal debounced_buttons  : std_logic_vector(c_NUM_BUTTONS - 1 downto 0);
    signal debounce_tick      : std_logic;

    type t_sync_stage is array (0 to c_NUM_BUTTONS - 1) of std_logic_vector(1 downto 0);
    signal sync_stage : t_sync_stage := (others => (others => '0'));

    type t_stable_count is array (0 to c_NUM_BUTTONS - 1) of natural range 0 to g_DEBOUNCE_STABLE_CNT - 1;
    signal stable_count : t_stable_count := (others => 0);
    signal prev_sync     : std_logic_vector(c_NUM_BUTTONS - 1 downto 0) := (others => '0');

begin

    -- raw_buttons is (4 downto 0); leftmost concatenation operand lands at the
    -- highest index, so list buttons in reverse of the 0=up..4=reset mapping
    -- above to get raw_buttons(0) = btnu_i, ..., raw_buttons(4) = btnc_i.
    raw_buttons <= btnc_i & btnr_i & btnl_i & btnd_i & btnu_i;

    u_debounce_tick_gen : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_DEBOUNCE_TICK_DIV
        )
        port map (
            clk_i  => clk_i,
            rst_i  => rst_i,
            tick_o => debounce_tick
        );

    gen_buttons : for i in 0 to c_NUM_BUTTONS - 1 generate

        -- 2-FF synchronizer: bring the async, bouncy button into the clk domain
        process (clk_i)
        begin
            if rising_edge(clk_i) then
                sync_stage(i)(0) <= raw_buttons(i);
                sync_stage(i)(1) <= sync_stage(i)(0);
            end if;
        end process;

        -- Debounce: sampled once per debounce_tick. A change only propagates
        -- once the synchronized value has been observed identically for
        -- g_DEBOUNCE_STABLE_CNT consecutive ticks in a row.
        process (clk_i)
        begin
            if rising_edge(clk_i) then
                if rst_i = '1' then
                    debounced_buttons(i) <= '0';
                    stable_count(i)      <= 0;
                    prev_sync(i)         <= '0';
                elsif debounce_tick = '1' then
                    if sync_stage(i)(1) = prev_sync(i) then
                        if stable_count(i) = g_DEBOUNCE_STABLE_CNT - 1 then
                            debounced_buttons(i) <= prev_sync(i);
                        else
                            stable_count(i) <= stable_count(i) + 1;
                        end if;
                    else
                        stable_count(i) <= 0;
                    end if;
                    prev_sync(i) <= sync_stage(i)(1);
                end if;
            end if;
        end process;

    end generate gen_buttons;

    move_up       <= debounced_buttons(0);
    move_down     <= debounced_buttons(1);
    move_left     <= debounced_buttons(2);
    move_right    <= debounced_buttons(3);
    reset_request <= debounced_buttons(4);

end architecture rtl;

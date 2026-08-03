--------------------------------------------------------------------------------
-- basys3_top
--
-- Checkpoint 0 smoke test: a ~1 Hz heartbeat on LED0. This entity is the only
-- place in the design allowed to know about physical Basys3 pins; all real
-- logic lives in board-agnostic modules under src/ and is instantiated here.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity basys3_top is
    generic (
        -- 100_000_000 Hz / 50_000_000 = toggle every 0.5 s -> 1 Hz square wave on the LED.
        -- Exposed as a generic (rather than a local constant) so simulation can
        -- override it to a small value; hardware always uses the default.
        g_HEARTBEAT_DIV : positive := 50_000_000
    );
    port (
        CLK100MHZ     : in  std_logic;
        BTNC          : in  std_logic;   -- reset button, active-high
        led_heartbeat : out std_logic    -- LED0
    );
end entity basys3_top;

architecture structural of basys3_top is

    signal rst_sync : std_logic_vector(1 downto 0) := (others => '0');
    signal rst      : std_logic;

    signal tick          : std_logic;
    signal heartbeat_reg : std_logic := '0';

begin

    -- 2-FF synchronizer: safely bring the async, bouncy push-button into the clk domain
    process (CLK100MHZ)
    begin
        if rising_edge(CLK100MHZ) then
            rst_sync(0) <= BTNC;
            rst_sync(1) <= rst_sync(0);
        end if;
    end process;
    rst <= rst_sync(1);

    u_clock_divider : entity work.clock_divider
        generic map (
            g_DIV_COUNT => g_HEARTBEAT_DIV
        )
        port map (
            clk_i  => CLK100MHZ,
            rst_i  => rst,
            tick_o => tick
        );

    -- Toggle the LED once per tick -> visible ~1 Hz blink
    process (CLK100MHZ)
    begin
        if rising_edge(CLK100MHZ) then
            if rst = '1' then
                heartbeat_reg <= '0';
            elsif tick = '1' then
                heartbeat_reg <= not heartbeat_reg;
            end if;
        end if;
    end process;

    led_heartbeat <= heartbeat_reg;

end architecture structural;

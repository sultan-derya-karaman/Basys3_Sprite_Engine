--------------------------------------------------------------------------------
-- basys3_top
--
-- This entity is the only place in the design allowed to know about
-- physical Basys3 pins; all real logic lives in board-agnostic modules
-- under src/ and is instantiated here.
--
-- BTNC is the board's single reset/restart control and reaches four things,
-- all consistently meaning "start over": the synchronized board-wide reset
-- (below), the sprite's reset_request, the game FSM's restart, and the score
-- reset. The FSM's automatic restart after GAME_OVER deliberately does NOT
-- go through rst, which is what lets the score survive it.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity basys3_top is
    generic (
        -- 100_000_000 Hz / 50_000_000 = toggle every 0.5 s -> 1 Hz square wave on the LED.
        -- Exposed as a generic (rather than a local constant) so simulation can
        -- override it to a small value; hardware always uses the default.
        g_HEARTBEAT_DIV : positive := 50_000_000
    );
    port (
        CLK100MHZ     : in  std_logic;
        BTNC          : in  std_logic;   -- reset button, active-high; also feeds sprite reset_request
        BTNU          : in  std_logic;   -- sprite move up
        BTND          : in  std_logic;   -- sprite move down
        BTNL          : in  std_logic;   -- sprite move left
        BTNR          : in  std_logic;   -- sprite move right
        led_heartbeat : out std_logic;   -- LED0
        led_collision : out std_logic;   -- LED1, lit while sprite1/sprite2 overlap
        led_game_over : out std_logic;   -- LED2, lit while the game FSM is in GAME_OVER
        Hsync         : out std_logic;
        Vsync         : out std_logic;
        vgaRed        : out std_logic_vector(3 downto 0);
        vgaGreen      : out std_logic_vector(3 downto 0);
        vgaBlue       : out std_logic_vector(3 downto 0);
        seg           : out std_logic_vector(6 downto 0);  -- 7-seg cathodes, active-low
        dp            : out std_logic;                     -- decimal point, active-low (unused)
        an            : out std_logic_vector(3 downto 0)   -- 7-seg digit anodes, active-low
    );
end entity basys3_top;

architecture structural of basys3_top is

    signal rst_sync : std_logic_vector(1 downto 0) := (others => '0');
    signal rst      : std_logic;

    signal tick          : std_logic;
    signal heartbeat_reg : std_logic := '0';

    signal clk_pixel : std_logic;

    signal rst_pixel_sync : std_logic_vector(1 downto 0) := (others => '0');
    signal rst_pixel      : std_logic;

    signal video_on : std_logic;
    signal pixel_x  : unsigned(9 downto 0);
    signal pixel_y  : unsigned(9 downto 0);

    -- collision and game_over each have two consumers (an LED plus, for
    -- game_over, score_counter), so they land in internal signals rather than
    -- being read back off the output ports
    signal collision_s : std_logic;
    signal game_over_s : std_logic;
    signal score_s     : unsigned(15 downto 0);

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

    u_pixel_clock : entity work.pixel_clock
        port map (
            clk_i       => CLK100MHZ,
            rst_i       => rst,
            clk_pixel_o => clk_pixel
        );

    -- 2-FF synchronizer: rst is registered in the CLK100MHZ domain, so it must be
    -- re-synchronized before use as a reset in the clk_pixel domain.
    process (clk_pixel)
    begin
        if rising_edge(clk_pixel) then
            rst_pixel_sync(0) <= rst;
            rst_pixel_sync(1) <= rst_pixel_sync(0);
        end if;
    end process;
    rst_pixel <= rst_pixel_sync(1);

    u_vga_timing : entity work.vga_timing
        port map (
            clk_i      => clk_pixel,
            rst_i      => rst_pixel,
            hsync_o    => Hsync,
            vsync_o    => Vsync,
            video_on_o => video_on,
            pixel_x_o  => pixel_x,
            pixel_y_o  => pixel_y
        );

    u_pixel_generator : entity work.pixel_generator
        port map (
            pixel_x_i  => pixel_x,
            pixel_y_i  => pixel_y,
            video_on_i => video_on,
            clk_i      => CLK100MHZ,
            rst_i      => rst,
            btnu_i     => BTNU,
            btnd_i     => BTND,
            btnl_i     => BTNL,
            btnr_i     => BTNR,
            btnc_i     => BTNC,
            red_o      => vgaRed,
            green_o    => vgaGreen,
            blue_o     => vgaBlue,
            collision_o => collision_s,
            game_over_o => game_over_s
        );

    led_collision <= collision_s;
    led_game_over <= game_over_s;

    -- Score is driven by the GAME_OVER transition, not by raw collision.
    -- Both would score once for a clean single collision, but keying off the
    -- FSM makes "exactly one point per GAME_OVER event" true by construction:
    -- once game_over is high it stays high for the whole episode, so any
    -- further collision activity while already in GAME_OVER produces no new
    -- rising edge and cannot score again.
    --
    -- The score survives the FSM's automatic restart (that path never asserts
    -- rst, so the counter is untouched) but BTNC zeroes it: rst is BTNC
    -- synchronized, so pressing it both clears the score and restarts the
    -- game immediately. clear_i is unused here - rst_i already covers it.
    u_score_counter : entity work.score_counter
        generic map (
            g_SCORE_WIDTH => 16
        )
        port map (
            clk_i   => CLK100MHZ,
            rst_i   => rst,
            event_i => game_over_s,
            clear_i => '0',
            score_o => score_s
        );

    u_seven_seg_driver : entity work.seven_seg_driver
        port map (
            clk_i   => CLK100MHZ,
            rst_i   => rst,
            value_i => score_s,
            seg_o   => seg,
            an_o    => an
        );

    dp <= '1';   -- decimal point off (active-low)

end architecture structural;

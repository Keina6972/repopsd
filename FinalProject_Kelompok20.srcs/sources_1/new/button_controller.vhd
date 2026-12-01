-- Gaby's Enigma - Button Controller
-- Synchronizes asynchronous push buttons, debounces them, and generates
-- a one-clock event for exactly one newly pressed button.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity button_controller is
    generic (
        DEBOUNCE_CYCLES : positive := 2_500_000
    );
    port (
        clk            : in  std_logic;
        rst            : in  std_logic; -- synchronous, active HIGH
        capture_enable : in  std_logic; -- normally driven by FSM input_enable
        btn_in         : in  std_logic_vector(3 downto 0);
        btn_code       : out std_logic_vector(1 downto 0);
        btn_valid      : out std_logic
    );
end entity button_controller;

architecture RTL of button_controller is
    type counter_array_t is array (0 to 3) of natural range 0 to DEBOUNCE_CYCLES - 1;

    signal sync_meta       : std_logic_vector(3 downto 0) := (others => '0');
    signal sync_sync       : std_logic_vector(3 downto 0) := (others => '0');
    signal stable_buttons  : std_logic_vector(3 downto 0) := (others => '0');
    signal stable_buttons_d: std_logic_vector(3 downto 0) := (others => '0');
    signal debounce_count  : counter_array_t := (others => 0);
    signal btn_code_reg    : std_logic_vector(1 downto 0) := (others => '0');
    signal btn_valid_reg   : std_logic := '0';
begin

    process(clk)
        variable rising_events : std_logic_vector(3 downto 0);
        variable event_count   : natural range 0 to 4;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                sync_meta        <= (others => '0');
                sync_sync        <= (others => '0');
                stable_buttons   <= (others => '0');
                stable_buttons_d <= (others => '0');
                debounce_count   <= (others => 0);
                btn_code_reg     <= (others => '0');
                btn_valid_reg    <= '0';
            else
                -- Two-flop synchronizer for asynchronous physical inputs.
                sync_meta <= btn_in;
                sync_sync <= sync_meta;

                -- Default: btn_valid is a one-clock pulse.
                btn_valid_reg <= '0';

                -- Independent debounce filters for the four buttons.
                for i in 0 to 3 loop
                    if sync_sync(i) = stable_buttons(i) then
                        debounce_count(i) <= 0;
                    elsif debounce_count(i) = DEBOUNCE_CYCLES - 1 then
                        stable_buttons(i) <= sync_sync(i);
                        debounce_count(i) <= 0;
                    else
                        debounce_count(i) <= debounce_count(i) + 1;
                    end if;
                end loop;

                -- Detect debounced rising edges. Update history even when
                -- capture is disabled so a button held before WAIT_INPUT
                -- does not become a delayed/false input event.
                rising_events := stable_buttons and not stable_buttons_d;
                stable_buttons_d <= stable_buttons;

                event_count := 0;
                for i in 0 to 3 loop
                    if rising_events(i) = '1' then
                        event_count := event_count + 1;
                    end if;
                end loop;

                -- Accept only exactly one new button press.
                -- Simultaneous presses are rejected instead of prioritized.
                if capture_enable = '1' and event_count = 1 then
                    if rising_events(0) = '1' then
                        btn_code_reg <= "00"; -- RED
                        btn_valid_reg <= '1';
                    elsif rising_events(1) = '1' then
                        btn_code_reg <= "01"; -- BLUE
                        btn_valid_reg <= '1';
                    elsif rising_events(2) = '1' then
                        btn_code_reg <= "10"; -- GREEN
                        btn_valid_reg <= '1';
                    elsif rising_events(3) = '1' then
                        btn_code_reg <= "11"; -- YELLOW
                        btn_valid_reg <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;

    btn_code  <= btn_code_reg;
    btn_valid <= btn_valid_reg;

end architecture RTL;

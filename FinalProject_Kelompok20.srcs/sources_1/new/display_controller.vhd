library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity display_controller is
    port (
        clk          : in std_logic;
        reset        : in std_logic;

        scan_tick    : in std_logic;

        score        : in std_logic_vector(7 downto 0);
        timer_value  : in std_logic_vector(7 downto 0);

        color_code   : in std_logic_vector(1 downto 0);
        led_enable   : in std_logic;

        game_over    : in std_logic;
        win           : in std_logic;

        seg          : out std_logic_vector(6 downto 0);
        digit_select : out std_logic_vector(3 downto 0);

        leds         : out std_logic_vector(3 downto 0);
        win_led      : out std_logic
    );
end display_controller;

architecture Behavioral of display_controller is

    signal digit_counter : integer range 0 to 3 := 0;

    signal score_tens : std_logic_vector(3 downto 0);
    signal score_ones : std_logic_vector(3 downto 0);

    signal timer_tens : std_logic_vector(3 downto 0);
    signal timer_ones : std_logic_vector(3 downto 0);

    signal current_digit : std_logic_vector(3 downto 0);

begin

    -- Score Conversion
    score_tens <= std_logic_vector(
        to_unsigned(to_integer(unsigned(score)) / 10, 4)
    );

    score_ones <= std_logic_vector(
        to_unsigned(to_integer(unsigned(score)) mod 10, 4)
    );

    -- Timer Conversion
    timer_tens <= std_logic_vector(
        to_unsigned(to_integer(unsigned(timer_value)) / 10, 4)
    );

    timer_ones <= std_logic_vector(
        to_unsigned(to_integer(unsigned(timer_value)) mod 10, 4)
    );

    -- Digit Multiplexing
    process(clk)
    begin
        if rising_edge(clk) then

            if reset = '1' then
                digit_counter <= 0;

            elsif scan_tick = '1' then

                if digit_counter = 3 then
                    digit_counter <= 0;
                else
                    digit_counter <= digit_counter + 1;
                end if;

            end if;

        end if;
    end process;

    -- Select Current Digit
    process(digit_counter, score_tens, score_ones,
            timer_tens, timer_ones)
    begin

        case digit_counter is

            when 0 =>
                current_digit <= score_tens;

            when 1 =>
                current_digit <= score_ones;

            when 2 =>
                current_digit <= timer_tens;

            when 3 =>
                current_digit <= timer_ones;

            when others =>
                current_digit <= "0000";

        end case;

    end process;

    -- Seven Segment Decoder
    decoder: entity work.seven_segment
        generic map (
            ACTIVE_LOW => false
        )
        port map (
            digit => current_digit,
            seg => seg
        );

    -- Digit Selection
    process(digit_counter)
    begin

        case digit_counter is

            when 0 =>
                digit_select <= "1110";

            when 1 =>
                digit_select <= "1101";

            when 2 =>
                digit_select <= "1011";

            when 3 =>
                digit_select <= "0111";

            when others =>
                digit_select <= "1111";

        end case;

    end process;

    -- LED Color Controller
    process(color_code, led_enable, game_over, win)
    begin

        leds <= "0000";

        if led_enable = '1' and
           game_over = '0' and
           win = '0' then

            case color_code is

                when "00" =>
                    leds <= "0001"; -- Red

                when "01" =>
                    leds <= "0010"; -- Green

                when "10" =>
                    leds <= "0100"; -- Blue

                when "11" =>
                    leds <= "1000"; -- Yellow

                when others =>
                    leds <= "0000";

            end case;

        end if;

    end process;

    -- WIN Indicator
    win_led <= '1' when win = '1' and game_over = '0'
               else '0';

end Behavioral;

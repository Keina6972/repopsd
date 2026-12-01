library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity buzzer_controller is
    generic (
        CLK_FREQ_HZ : integer := 125000000
    );

    port (
        clk              : in std_logic;
        reset            : in std_logic;

        color_code       : in std_logic_vector(1 downto 0);
        tone_enable      : in std_logic;

        correct_feedback : in std_logic;
        game_over        : in std_logic;
        win              : in std_logic;

        buzzer           : out std_logic
    );
end buzzer_controller;

architecture Behavioral of buzzer_controller is

    signal tone_frequency : integer := 262;

    signal tone_counter : integer := 0;

    signal buzzer_reg : std_logic := '0';

    signal sound_enable : std_logic := '0';

begin

    -- Tone Selection
    process(color_code, tone_enable,
            correct_feedback, game_over, win)
    begin

        tone_frequency <= 262;
        sound_enable <= '0';

        if game_over = '1' then

            tone_frequency <= 196;
            sound_enable <= '1';

        elsif win = '1' then

            tone_frequency <= 880;
            sound_enable <= '1';

        elsif correct_feedback = '1' then

            tone_frequency <= 784;
            sound_enable <= '1';

        elsif tone_enable = '1' then

            sound_enable <= '1';

            case color_code is

                when "00" =>
                    tone_frequency <= 262;

                when "01" =>
                    tone_frequency <= 330;

                when "10" =>
                    tone_frequency <= 392;

                when "11" =>
                    tone_frequency <= 523;

                when others =>
                    tone_frequency <= 262;

            end case;

        end if;

    end process;

    -- Buzzer Frequency Generator
    process(clk)
    begin

        if rising_edge(clk) then

            if reset = '1' then

                tone_counter <= 0;
                buzzer_reg <= '0';

            elsif sound_enable = '1' then

                if tone_counter >=
                   (CLK_FREQ_HZ / (2 * tone_frequency)) - 1 then

                    tone_counter <= 0;
                    buzzer_reg <= not buzzer_reg;

                else

                    tone_counter <= tone_counter + 1;

                end if;

            else

                tone_counter <= 0;
                buzzer_reg <= '0';

            end if;

        end if;

    end process;

    buzzer <= buzzer_reg;

end Behavioral;

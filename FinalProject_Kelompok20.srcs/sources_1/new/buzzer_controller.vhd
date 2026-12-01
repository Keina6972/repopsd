----------------------------------------------------------------------------------
-- Module Name: buzzer_controller - Behavioral
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Description:
--   Menghasilkan sinyal gelombang kotak untuk buzzer sesuai warna (00..11),
--   feedback jawaban/level benar (pulse-stretched), game over, dan win.
--   Menggunakan konstanta half-period yang dihitung saat kompilasi sehingga
--   tidak menghasilkan pembagi integer 32-bit di jalur kritis clock 125 MHz.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity buzzer_controller is
    generic (
        CLK_FREQ_HZ     : positive := 125_000_000;
        FEEDBACK_CYCLES : positive := 12_500_000
    );
    port (
        clk              : in  std_logic;
        reset            : in  std_logic;

        color_code       : in  std_logic_vector(1 downto 0);
        tone_enable      : in  std_logic;

        correct_feedback : in  std_logic;
        game_over        : in  std_logic;
        win              : in  std_logic;

        buzzer           : out std_logic
    );
end buzzer_controller;

architecture Behavioral of buzzer_controller is

    function calc_half_period(clk_hz : positive; freq_hz : positive) return positive is
        constant raw : integer := clk_hz / (2 * freq_hz);
    begin
        if raw < 1 then
            return 1;
        else
            return raw;
        end if;
    end function calc_half_period;

    constant HP_GAME_OVER : positive := calc_half_period(CLK_FREQ_HZ, 196); -- G3
    constant HP_RED       : positive := calc_half_period(CLK_FREQ_HZ, 262); -- C4
    constant HP_BLUE      : positive := calc_half_period(CLK_FREQ_HZ, 330); -- E4
    constant HP_GREEN     : positive := calc_half_period(CLK_FREQ_HZ, 392); -- G4
    constant HP_YELLOW    : positive := calc_half_period(CLK_FREQ_HZ, 523); -- C5
    constant HP_CORRECT   : positive := calc_half_period(CLK_FREQ_HZ, 784); -- G5
    constant HP_WIN       : positive := calc_half_period(CLK_FREQ_HZ, 880); -- A5

    signal half_period_limit : positive range 1 to HP_GAME_OVER := HP_RED;
    signal tone_counter      : natural range 0 to HP_GAME_OVER := 0;
    signal feedback_timer    : natural range 0 to FEEDBACK_CYCLES := 0;
    signal feedback_active   : std_logic := '0';
    signal buzzer_reg        : std_logic := '0';
    signal sound_enable      : std_logic := '0';

begin

    feedback_active <= '1' when feedback_timer > 0 else '0';

    -- Seleksi periode nada secara kombinasional dari konstanta kompilasi
    process(color_code, tone_enable, feedback_active, game_over, win)
    begin
        half_period_limit <= HP_RED;
        sound_enable      <= '0';

        if game_over = '1' then
            half_period_limit <= HP_GAME_OVER;
            sound_enable      <= '1';
        elsif win = '1' then
            half_period_limit <= HP_WIN;
            sound_enable      <= '1';
        elsif feedback_active = '1' then
            half_period_limit <= HP_CORRECT;
            sound_enable      <= '1';
        elsif tone_enable = '1' then
            sound_enable <= '1';
            case color_code is
                when "00"   => half_period_limit <= HP_RED;
                when "01"   => half_period_limit <= HP_BLUE;
                when "10"   => half_period_limit <= HP_GREEN;
                when "11"   => half_period_limit <= HP_YELLOW;
                when others => half_period_limit <= HP_RED;
            end case;
        end if;
    end process;

    -- Pulse-stretcher untuk correct_feedback & generator frekuensi buzzer
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                tone_counter   <= 0;
                feedback_timer <= 0;
                buzzer_reg     <= '0';
            else
                if correct_feedback = '1' then
                    feedback_timer <= FEEDBACK_CYCLES;
                elsif feedback_timer > 0 then
                    feedback_timer <= feedback_timer - 1;
                end if;

                if sound_enable = '1' then
                    if tone_counter >= half_period_limit - 1 then
                        tone_counter <= 0;
                        buzzer_reg   <= not buzzer_reg;
                    else
                        tone_counter <= tone_counter + 1;
                    end if;
                else
                    tone_counter <= 0;
                    buzzer_reg   <= '0';
                end if;
            end if;
        end if;
    end process;

    buzzer <= buzzer_reg;

end Behavioral;

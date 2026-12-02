----------------------------------------------------------------------------------
-- Module Name: buzzer_controller - Behavioral
-- Gaby's Enigma - Simon Says (Tanpa 7-Segment: Tambahan Indikator Sisa Waktu)
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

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
        timer_active     : in  std_logic;
        time_left        : in  timer_t;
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

    function calc_cycles(clk_hz : positive; divisor : positive) return positive is
        constant raw : integer := clk_hz / divisor;
    begin
        if raw < 1 then
            return 1;
        else
            return raw;
        end if;
    end function calc_cycles;

    constant HP_GAME_OVER  : positive := calc_half_period(CLK_FREQ_HZ, 196);
    constant HP_RED        : positive := calc_half_period(CLK_FREQ_HZ, 262);
    constant HP_BLUE       : positive := calc_half_period(CLK_FREQ_HZ, 330);
    constant HP_GREEN      : positive := calc_half_period(CLK_FREQ_HZ, 392);
    constant HP_YELLOW     : positive := calc_half_period(CLK_FREQ_HZ, 523);
    constant HP_CORRECT    : positive := calc_half_period(CLK_FREQ_HZ, 784);
    constant HP_WIN        : positive := calc_half_period(CLK_FREQ_HZ, 880);
    constant HP_TIME_WARN  : positive := calc_half_period(CLK_FREQ_HZ, 1000);
    constant HP_TIME_CRIT  : positive := calc_half_period(CLK_FREQ_HZ, 1320);

    -- Parameter bunyi beep peringatan sisa waktu (3 detik terakhir)
    constant BEEP_ON_CYCLES     : positive := calc_cycles(CLK_FREQ_HZ, 16); -- ~62.5 ms
    constant WARN_PERIOD_CYCLES : positive := CLK_FREQ_HZ;                  -- 1.0 detik (sisa 3 & 2 dtk)
    constant CRIT_PERIOD_CYCLES : positive := calc_cycles(CLK_FREQ_HZ, 2);  -- 0.5 detik (sisa 1 dtk)

    signal selected_half_period  : positive range 1 to HP_GAME_OVER := HP_RED;
    signal selected_sound_enable : std_logic := '0';
    signal tone_counter          : natural range 0 to HP_GAME_OVER := 0;
    signal feedback_timer        : natural range 0 to FEEDBACK_CYCLES := 0;
    signal warn_counter          : natural range 0 to CLK_FREQ_HZ := 0;
    signal time_beep_active      : std_logic := '0';
    signal buzzer_reg            : std_logic := '0';
    signal feedback_active       : std_logic;

begin

    feedback_active <= '1' when feedback_timer > 0 else '0';

    -- Pembangkit pulsa beep peringatan waktu hampir habis (<= 3 detik)
    process(clk)
        variable t_val      : natural range 0 to 31;
        variable period_max : positive;
    begin
        if rising_edge(clk) then
            if reset = '1' then
                warn_counter     <= 0;
                time_beep_active <= '0';
            else
                t_val := to_integer(time_left);

                if timer_active = '1' and t_val >= 1 and t_val <= 3 then
                    if t_val = 1 then
                        period_max := CRIT_PERIOD_CYCLES;
                    else
                        period_max := WARN_PERIOD_CYCLES;
                    end if;

                    if warn_counter < BEEP_ON_CYCLES then
                        time_beep_active <= '1';
                    else
                        time_beep_active <= '0';
                    end if;

                    if warn_counter >= period_max - 1 then
                        warn_counter <= 0;
                    else
                        warn_counter <= warn_counter + 1;
                    end if;
                else
                    warn_counter     <= 0;
                    time_beep_active <= '0';
                end if;
            end if;
        end if;
    end process;

    -- Pemilihan nada berdasarkan prioritas
    process(clk)
        variable next_half_period  : positive range 1 to HP_GAME_OVER;
        variable next_sound_enable : std_logic;
    begin
        if rising_edge(clk) then
            if reset = '1' then
                selected_half_period  <= HP_RED;
                selected_sound_enable <= '0';
            else
                next_half_period  := HP_RED;
                next_sound_enable := '0';

                if game_over = '1' then
                    next_half_period  := HP_GAME_OVER;
                    next_sound_enable := '1';
                elsif win = '1' then
                    next_half_period  := HP_WIN;
                    next_sound_enable := '1';
                elsif feedback_active = '1' then
                    next_half_period  := HP_CORRECT;
                    next_sound_enable := '1';
                elsif tone_enable = '1' then
                    next_sound_enable := '1';
                    case color_code is
                        when "00"   => next_half_period := HP_RED;
                        when "01"   => next_half_period := HP_BLUE;
                        when "10"   => next_half_period := HP_GREEN;
                        when "11"   => next_half_period := HP_YELLOW;
                        when others => next_half_period := HP_RED;
                    end case;
                elsif time_beep_active = '1' then
                    next_sound_enable := '1';
                    if time_left = to_unsigned(1, timer_t'length) then
                        next_half_period := HP_TIME_CRIT;
                    else
                        next_half_period := HP_TIME_WARN;
                    end if;
                end if;

                selected_half_period  <= next_half_period;
                selected_sound_enable <= next_sound_enable;
            end if;
        end if;
    end process;

    -- Pulse stretcher dan pembangkit gelombang kotak buzzer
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

                if selected_sound_enable = '1' then
                    if tone_counter >= selected_half_period - 1 then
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
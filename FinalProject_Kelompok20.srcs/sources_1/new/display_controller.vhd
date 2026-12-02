----------------------------------------------------------------------------------
-- Module Name: display_controller - Behavioral
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Description:
--   Mengendalikan:
--   1. Pemutaran urutan warna (sequence playback) dari sequence_memory saat
--      dipicu display_start oleh game_fsm, lalu mengirim pulsa display_done.
--   2. Output 4 LED warna (RED="00" -> leds(0), BLUE="01" -> leds(1),
--      GREEN="10" -> leds(2), YELLOW="11" -> leds(3)) serta sinyal nada buzzer.
--   3. Multiplexing 4 digit seven-segment untuk menampilkan skor (2 digit kiri)
--      dan sisa waktu timer (2 digit kanan) tanpa pembagi integer 8-bit.
--   4. Indikator LED WIN dan GAME_OVER.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity display_controller is
    generic (
        ON_CYCLES_NORMAL : positive := 62_500_000; -- 0.50 s @ 125 MHz
        ON_CYCLES_HARD   : positive := 31_250_000; -- 0.25 s @ 125 MHz
        GAP_CYCLES       : positive := 18_750_000  -- 0.15 s @ 125 MHz
    );
    port (
        clk             : in  std_logic;
        reset           : in  std_logic;
        scan_tick       : in  std_logic;

        -- Data skor dan timer
        score           : in  score_t;
        timer_value     : in  timer_t;

        -- Kontrol sequence playback (antarmuka game_fsm & sequence_memory)
        display_start   : in  std_logic;
        display_length  : in  level_t;
        difficulty_mode : in  std_logic;
        seq_data        : in  color_t;
        seq_read_addr   : out address_t;
        display_done    : out std_logic;

        -- Echo tombol pemain saat fase input
        echo_color      : in  color_t;
        echo_enable     : in  std_logic;

        -- Status permainan
        game_over       : in  std_logic;
        win             : in  std_logic;

        -- Output ke buzzer & perangkat tampilan
        tone_color      : out color_t;
        tone_enable     : out std_logic;
        seg             : out std_logic_vector(6 downto 0);
        digit_select    : out std_logic_vector(3 downto 0);
        leds            : out std_logic_vector(3 downto 0);
        win_led         : out std_logic;
        game_over_led   : out std_logic
    );
end display_controller;

architecture Behavioral of display_controller is
    type disp_state_t is (DISP_IDLE, DISP_ON, DISP_GAP);

    signal disp_state       : disp_state_t := DISP_IDLE;
    signal len_reg          : level_t := (others => '0');
    signal idx_reg          : address_t := (others => '0');
    signal step_counter     : natural range 0 to ON_CYCLES_NORMAL := 0;
    signal hard_latched     : std_logic := '0';
    signal display_done_reg : std_logic := '0';

    signal active_color     : color_t := RED;
    signal active_led_en    : std_logic := '0';

    -- Register khusus jalur audio untuk memutus jalur kombinasi
    -- sequence_memory -> display_controller -> buzzer_controller.
    signal tone_color_reg   : color_t := RED;
    signal tone_enable_reg  : std_logic := '0';

    signal digit_counter    : integer range 0 to 3 := 0;
    signal score_tens       : std_logic_vector(3 downto 0);
    signal score_ones       : std_logic_vector(3 downto 0);
    signal timer_tens       : std_logic_vector(3 downto 0);
    signal timer_ones       : std_logic_vector(3 downto 0);
    signal current_digit    : std_logic_vector(3 downto 0);

    -- Konversi BCD ringan untuk nilai 0..31 tanpa pembagi integer
    procedure to_bcd_0_31(
        val  : in  unsigned;
        tens : out std_logic_vector(3 downto 0);
        ones : out std_logic_vector(3 downto 0)
    ) is
        variable v : natural range 0 to 31;
    begin
        v := to_integer(val);
        if v >= 30 then
            tens := "0011";
            ones := std_logic_vector(to_unsigned(v - 30, 4));
        elsif v >= 20 then
            tens := "0010";
            ones := std_logic_vector(to_unsigned(v - 20, 4));
        elsif v >= 10 then
            tens := "0001";
            ones := std_logic_vector(to_unsigned(v - 10, 4));
        else
            tens := "0000";
            ones := std_logic_vector(to_unsigned(v, 4));
        end if;
    end procedure to_bcd_0_31;

begin

    --------------------------------------------------------------------
    -- 1. Sequence Playback FSM (menyalakan LED & nada berurutan 0..len-1)
    --------------------------------------------------------------------
    process(clk)
        variable target_on_cycles : positive;
    begin
        if rising_edge(clk) then
            if reset = '1' then
                disp_state       <= DISP_IDLE;
                len_reg          <= (others => '0');
                idx_reg          <= (others => '0');
                step_counter     <= 0;
                hard_latched     <= '0';
                display_done_reg <= '0';
            else
                display_done_reg <= '0';

                case disp_state is
                    when DISP_IDLE =>
                        step_counter <= 0;
                        idx_reg      <= (others => '0');
                        if display_start = '1' then
                            if display_length = 0 then
                                display_done_reg <= '1';
                            else
                                len_reg      <= display_length;
                                hard_latched <= difficulty_mode;
                                disp_state   <= DISP_ON;
                            end if;
                        end if;

                    when DISP_ON =>
                        if hard_latched = '1' then
                            target_on_cycles := ON_CYCLES_HARD;
                        else
                            target_on_cycles := ON_CYCLES_NORMAL;
                        end if;

                        if step_counter >= target_on_cycles - 1 then
                            step_counter <= 0;
                            disp_state   <= DISP_GAP;
                        else
                            step_counter <= step_counter + 1;
                        end if;

                    when DISP_GAP =>
                        if step_counter >= GAP_CYCLES - 1 then
                            step_counter <= 0;
                            if idx_reg + 1 >= len_reg then
                                disp_state       <= DISP_IDLE;
                                display_done_reg <= '1';
                            else
                                idx_reg    <= idx_reg + 1;
                                disp_state <= DISP_ON;
                            end if;
                        else
                            step_counter <= step_counter + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    seq_read_addr <= idx_reg;
    display_done  <= display_done_reg;

    -- Pilih sumber warna: playback sequence lebih prioritas daripada echo tombol
    active_color  <= seq_data when disp_state = DISP_ON else echo_color;
    active_led_en <= '1' when (disp_state = DISP_ON) or (echo_enable = '1') else '0';

    -- Pipeline satu clock pada jalur audio. LED tetap memakai sinyal
    -- kombinasi asli; hanya jalur buzzer yang diregistrasi.
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                tone_color_reg  <= RED;
                tone_enable_reg <= '0';
            else
                tone_color_reg <= active_color;
                if active_led_en = '1' and game_over = '0' and win = '0' then
                    tone_enable_reg <= '1';
                else
                    tone_enable_reg <= '0';
                end if;
            end if;
        end if;
    end process;

    tone_color  <= tone_color_reg;
    tone_enable <= tone_enable_reg;

    --------------------------------------------------------------------
    -- 2. Konversi BCD untuk Score (0..10) dan Timer (0..31)
    --------------------------------------------------------------------
    process(score, timer_value)
        variable s_tens, s_ones : std_logic_vector(3 downto 0);
        variable t_tens, t_ones : std_logic_vector(3 downto 0);
    begin
        to_bcd_0_31(score, s_tens, s_ones);
        to_bcd_0_31(timer_value, t_tens, t_ones);
        score_tens <= s_tens;
        score_ones <= s_ones;
        timer_tens <= t_tens;
        timer_ones <= t_ones;
    end process;

    --------------------------------------------------------------------
    -- 3. Multiplexing 4-Digit Seven-Segment
    --------------------------------------------------------------------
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

    process(digit_counter, score_tens, score_ones, timer_tens, timer_ones)
    begin
        case digit_counter is
            when 0      => current_digit <= score_tens;
            when 1      => current_digit <= score_ones;
            when 2      => current_digit <= timer_tens;
            when 3      => current_digit <= timer_ones;
            when others => current_digit <= "0000";
        end case;
    end process;

    decoder: entity work.seven_segment
        generic map (
            ACTIVE_LOW => false
        )
        port map (
            digit => current_digit,
            seg   => seg
        );

    process(digit_counter)
    begin
        case digit_counter is
            when 0      => digit_select <= "1110";
            when 1      => digit_select <= "1101";
            when 2      => digit_select <= "1011";
            when 3      => digit_select <= "0111";
            when others => digit_select <= "1111";
        end case;
    end process;

    --------------------------------------------------------------------
    -- 4. Kontrol LED Warna (sesuai game_pkg: 00=RED, 01=BLUE, 10=GREEN, 11=YELLOW)
    --------------------------------------------------------------------
    process(active_color, active_led_en, game_over, win)
    begin
        leds <= "0000";

        if active_led_en = '1' and game_over = '0' and win = '0' then
            case active_color is
                when RED    => leds <= "0001"; -- LED0 = Red
                when BLUE   => leds <= "0010"; -- LED1 = Blue
                when GREEN  => leds <= "0100"; -- LED2 = Green
                when YELLOW => leds <= "1000"; -- LED3 = Yellow
                when others => leds <= "0000";
            end case;
        end if;
    end process;

    win_led       <= '1' when win = '1' and game_over = '0' else '0';
    game_over_led <= '1' when game_over = '1' else '0';

end Behavioral;

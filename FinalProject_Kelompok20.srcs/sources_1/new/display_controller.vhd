----------------------------------------------------------------------------------
-- Module Name: display_controller - Behavioral
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Description:
--   1. Sequence playback ke 4 LED warna eksternal (Pmod JC) & buzzer.
--   2. Output 4 LED on-board Zybo Z7-10 (board_leds):
--      - IDLE ("00")      : High Score dalam biner 4-bit (0..10)
--      - PLAYING ("01")   : Current Level dalam biner 4-bit (1..10)
--      - GAME_OVER ("10") : Kedip bergantian 1010 <-> 0101
--      - WIN ("11")       : Running LED 0001 -> 0010 -> 0100 -> 1000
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

        -- Data status & skor untuk LED on-board
        level_value     : in  level_t;
        high_score      : in  score_t;
        game_status     : in  std_logic_vector(1 downto 0);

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

        -- Output ke buzzer & LED
        tone_color      : out color_t;
        tone_enable     : out std_logic;
        leds            : out std_logic_vector(3 downto 0); -- 4 LED warna eksternal
        board_leds      : out std_logic_vector(3 downto 0)  -- 4 LED on-board Zybo (LD3..LD0)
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

    signal tone_color_reg   : color_t := RED;
    signal tone_enable_reg  : std_logic := '0';

    -- Timer animasi 250 ms berbasis scan_tick (1000 Hz) untuk pola WIN & GAME_OVER
    signal anim_counter     : natural range 0 to 249 := 0;
    signal blink_phase      : std_logic := '0';
    signal chase_step       : natural range 0 to 3 := 0;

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

    active_color  <= seq_data when disp_state = DISP_ON else echo_color;
    active_led_en <= '1' when (disp_state = DISP_ON) or (echo_enable = '1') else '0';

    -- Pipeline satu clock pada jalur audio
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
    -- 2. Pembangkit Pola Kedip / Running LED untuk Status WIN & GAME_OVER
    --------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                anim_counter <= 0;
                blink_phase  <= '0';
                chase_step   <= 0;
            elsif scan_tick = '1' then
                if anim_counter = 249 then
                    anim_counter <= 0;
                    blink_phase  <= not blink_phase;
                    if chase_step = 3 then
                        chase_step <= 0;
                    else
                        chase_step <= chase_step + 1;
                    end if;
                else
                    anim_counter <= anim_counter + 1;
                end if;
            end if;
        end if;
    end process;

    --------------------------------------------------------------------
    -- 3. Tampilan 4 LED On-Board Zybo (High Score / Current Level / Status)
    --------------------------------------------------------------------
    process(game_status, high_score, level_value, blink_phase, chase_step)
    begin
        case game_status is
            when "00" => -- IDLE: tampilkan High Score dalam biner 4-bit
                board_leds <= std_logic_vector(high_score);

            when "01" => -- PLAYING: tampilkan Current Level dalam biner 4-bit
                board_leds <= std_logic_vector(level_value);

            when "10" => -- GAME OVER: kedip selang-seling
                if blink_phase = '1' then
                    board_leds <= "1010";
                else
                    board_leds <= "0101";
                end if;

            when "11" => -- WIN: running LED berurutan
                case chase_step is
                    when 0      => board_leds <= "0001";
                    when 1      => board_leds <= "0010";
                    when 2      => board_leds <= "0100";
                    when others => board_leds <= "1000";
                end case;

            when others =>
                board_leds <= "0000";
        end case;
    end process;

    --------------------------------------------------------------------
    -- 4. Kontrol 4 LED Warna Eksternal (00=RED, 01=BLUE, 10=GREEN, 11=YELLOW)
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

end Behavioral;
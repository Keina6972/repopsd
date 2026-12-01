----------------------------------------------------------------------------------
-- Module Name: top_module - Structural
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Target Devices: Digilent Zybo Z7-10 (xc7z010clg400-1)
-- Description:
--   Top-level integration menghubungkan seluruh modul permainan Simon Says:
--   clock_divider, button_controller, game_fsm, lfsr, sequence_memory,
--   answer_validator, score_counter, timer, display_controller, dan
--   buzzer_controller.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity top_module is
    generic (
        CLK_FREQ_HZ      : positive := 125_000_000;
        SCAN_FREQ_HZ     : positive := 1000;
        DEBOUNCE_CYCLES  : positive := 2_500_000;
        ON_CYCLES_NORMAL : positive := 62_500_000;
        ON_CYCLES_HARD   : positive := 31_250_000;
        GAP_CYCLES       : positive := 18_750_000;
        FEEDBACK_CYCLES  : positive := 12_500_000;
        ECHO_CYCLES      : positive := 18_750_000
    );
    port (
        clk           : in  std_logic;
        sw            : in  std_logic_vector(3 downto 0); -- sw(0)=start, sw(1)=hard, sw(2)=restart, sw(3)=rst
        btn           : in  std_logic_vector(3 downto 0); -- btn(0..3)=RED, BLUE, GREEN, YELLOW
        led           : out std_logic_vector(3 downto 0);
        win_led       : out std_logic;
        game_over_led : out std_logic;
        seg           : out std_logic_vector(6 downto 0);
        digit_select  : out std_logic_vector(3 downto 0);
        buzzer        : out std_logic
    );
end entity top_module;

architecture Structural of top_module is
    -- Sinkronisasi switch fisik
    signal sw_meta          : std_logic_vector(3 downto 0) := (others => '0');
    signal sw_sync          : std_logic_vector(3 downto 0) := (others => '0');
    signal restart_sw_d     : std_logic := '0';
    signal restart_pulse    : std_logic := '0';

    signal rst_sys          : std_logic;
    signal start_enable     : std_logic;
    signal hard_mode_switch : std_logic;

    -- Clock divider
    signal scan_tick        : std_logic;

    -- Button controller
    signal button_code      : color_t;
    signal button_valid     : std_logic;

    -- Game FSM <-> Subsystem control
    signal answer_correct      : std_logic;
    signal display_done        : std_logic;
    signal timeout             : std_logic;
    signal current_level       : level_t;

    signal game_reset          : std_logic;
    signal sequence_clear      : std_logic;
    signal random_next         : std_logic;
    signal sequence_write_en   : std_logic;
    signal sequence_write_addr : address_t;

    signal display_start       : std_logic;
    signal display_length      : level_t;

    signal input_enable        : std_logic;
    signal input_check_enable  : std_logic;
    signal check_read_addr     : address_t;
    signal checked_button_code : color_t;

    signal timer_load          : std_logic;
    signal timer_run           : std_logic;
    signal score_increment     : std_logic;
    signal level_increment     : std_logic;
    signal difficulty_mode     : std_logic;
    signal game_over_req       : std_logic;
    signal win_req             : std_logic;
    signal game_status         : std_logic_vector(1 downto 0);

    -- LFSR & Sequence Memory
    signal random_color        : color_t;
    signal disp_read_addr      : address_t;
    signal seq_read_addr       : address_t;
    signal seq_read_data       : color_t;
    signal seq_read_valid      : std_logic;

    -- Score & Timer
    signal current_score       : score_t;
    signal high_score          : score_t;
    signal score_win           : std_logic;
    signal time_left           : timer_t;

    -- Display & Buzzer
    signal disp_tone_color     : color_t;
    signal disp_tone_enable    : std_logic;
    signal echo_timer          : natural range 0 to ECHO_CYCLES := 0;
    signal echo_color_reg      : color_t := RED;
    signal echo_enable         : std_logic := '0';
    signal rst_or_game_reset   : std_logic;
begin

    --------------------------------------------------------------------
    -- 1. Sinkronisasi switch & pembangkit pulsa restart
    --------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            sw_meta       <= sw;
            sw_sync       <= sw_meta;
            restart_sw_d  <= sw_sync(2);
            restart_pulse <= sw_sync(2) and (not restart_sw_d);
        end if;
    end process;

    start_enable      <= sw_sync(0);
    hard_mode_switch  <= sw_sync(1);
    rst_sys           <= sw_sync(3);
    rst_or_game_reset <= rst_sys or game_reset;

    --------------------------------------------------------------------
    -- 2. Echo visual/audio saat pemain menekan tombol
    --------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if rst_or_game_reset = '1' or display_start = '1' then
                echo_timer     <= 0;
                echo_color_reg <= RED;
            elsif button_valid = '1' then
                echo_timer     <= ECHO_CYCLES;
                echo_color_reg <= button_code;
            elsif echo_timer > 0 then
                echo_timer <= echo_timer - 1;
            end if;
        end if;
    end process;

    echo_enable <= '1' when echo_timer > 0 else '0';

    --------------------------------------------------------------------
    -- 3. Instansiasi seluruh sub-modul
    --------------------------------------------------------------------
    u_clock_divider : entity work.clock_divider
        generic map (
            CLK_FREQ_HZ  => CLK_FREQ_HZ,
            SCAN_FREQ_HZ => SCAN_FREQ_HZ
        )
        port map (
            clk          => clk,
            reset        => rst_sys,
            scan_tick    => scan_tick,
            one_sec_tick => open
        );

    u_button_controller : entity work.button_controller
        generic map (
            DEBOUNCE_CYCLES => DEBOUNCE_CYCLES
        )
        port map (
            clk            => clk,
            rst            => rst_sys,
            capture_enable => input_enable,
            btn_in         => btn,
            btn_code       => button_code,
            btn_valid      => button_valid
        );

    u_game_fsm : entity work.game_fsm
        port map (
            clk                 => clk,
            rst                 => rst_sys,
            start_enable        => start_enable,
            restart_pulse       => restart_pulse,
            hard_mode_switch    => hard_mode_switch,
            button_valid        => button_valid,
            button_code         => button_code,
            answer_correct      => answer_correct,
            display_done        => display_done,
            timeout             => timeout,
            current_level       => current_level,
            game_reset          => game_reset,
            sequence_clear      => sequence_clear,
            random_next         => random_next,
            sequence_write_en   => sequence_write_en,
            sequence_write_addr => sequence_write_addr,
            display_start       => display_start,
            display_length      => display_length,
            input_enable        => input_enable,
            input_check_enable  => input_check_enable,
            check_read_addr     => check_read_addr,
            checked_button_code => checked_button_code,
            timer_load          => timer_load,
            timer_run           => timer_run,
            score_increment     => score_increment,
            level_increment     => level_increment,
            difficulty_mode     => difficulty_mode,
            game_over_req       => game_over_req,
            win_req             => win_req,
            game_status         => game_status
        );

    u_lfsr : entity work.lfsr
        generic map (
            SEED => x"ACE1"
        )
        port map (
            clk          => clk,
            rst          => rst_sys,
            random_next  => random_next,
            random_color => random_color
        );

    -- Multiplexing alamat baca sequence_memory antara fase validasi dan fase display
    seq_read_addr <= check_read_addr when input_check_enable = '1' else disp_read_addr;

    u_sequence_memory : entity work.sequence_memory
        port map (
            clk        => clk,
            rst        => rst_sys,
            clear      => sequence_clear,
            write_en   => sequence_write_en,
            write_addr => sequence_write_addr,
            write_data => random_color,
            read_addr  => seq_read_addr,
            read_data  => seq_read_data,
            read_valid => seq_read_valid
        );

    u_answer_validator : entity work.answer_validator
        port map (
            enable_check => input_check_enable,
            btn_code     => checked_button_code,
            seq_data     => seq_read_data,
            seq_valid    => seq_read_valid,
            is_correct   => answer_correct,
            is_wrong     => open
        );

    u_score_counter : entity work.score_counter
        port map (
            clk             => clk,
            reset           => rst_sys,
            restart         => game_reset,
            score_increment => score_increment,
            level_increment => level_increment,
            level           => current_level,
            score           => current_score,
            high_score      => high_score,
            win             => score_win
        );

    u_timer : entity work.timer
        generic map (
            CLK_FREQ => CLK_FREQ_HZ
        )
        port map (
            clk          => clk,
            reset        => rst_or_game_reset,
            load_timer   => timer_load,
            enable_timer => timer_run,
            hard_mode    => difficulty_mode,
            level        => current_level,
            time_left    => time_left,
            timeout      => timeout
        );

    u_display_controller : entity work.display_controller
        generic map (
            ON_CYCLES_NORMAL => ON_CYCLES_NORMAL,
            ON_CYCLES_HARD   => ON_CYCLES_HARD,
            GAP_CYCLES       => GAP_CYCLES
        )
        port map (
            clk             => clk,
            reset           => rst_or_game_reset,
            scan_tick       => scan_tick,
            score           => current_score,
            timer_value     => time_left,
            display_start   => display_start,
            display_length  => display_length,
            difficulty_mode => difficulty_mode,
            seq_data        => seq_read_data,
            seq_read_addr   => disp_read_addr,
            display_done    => display_done,
            echo_color      => echo_color_reg,
            echo_enable     => echo_enable,
            game_over       => game_over_req,
            win             => win_req,
            tone_color      => disp_tone_color,
            tone_enable     => disp_tone_enable,
            seg             => seg,
            digit_select    => digit_select,
            leds            => led,
            win_led         => win_led,
            game_over_led   => game_over_led
        );

    u_buzzer_controller : entity work.buzzer_controller
        generic map (
            CLK_FREQ_HZ     => CLK_FREQ_HZ,
            FEEDBACK_CYCLES => FEEDBACK_CYCLES
        )
        port map (
            clk              => clk,
            reset            => rst_or_game_reset,
            color_code       => disp_tone_color,
            tone_enable      => disp_tone_enable,
            correct_feedback => score_increment,
            game_over        => game_over_req,
            win              => win_req,
            buzzer           => buzzer
        );

end architecture Structural;

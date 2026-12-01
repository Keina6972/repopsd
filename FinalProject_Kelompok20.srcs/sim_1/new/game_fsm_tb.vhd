-- GABY'S ENIGMA - FSM / INPUT PATH TESTBENCH
-- VHDL-2008
-- Tests the revised button_controller + game_fsm + answer_validator path.
-- Sequence memory, LFSR, display completion, and score/level counters are
-- modeled locally so this testbench can run before top_module is integrated.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use std.env.all;
use work.game_pkg.ALL;

entity game_fsm_tb is
end entity game_fsm_tb;

architecture SIM of game_fsm_tb is
    constant CLK_PERIOD : time := 10 ns;

    signal clk              : std_logic := '0';
    signal rst              : std_logic := '1';

    -- Simulated physical controls (active HIGH)
    signal start_enable     : std_logic := '0';
    signal restart_pulse    : std_logic := '0';
    signal hard_mode_switch : std_logic := '0';
    signal buttons_raw      : std_logic_vector(3 downto 0) := (others => '0');

    -- Button controller outputs
    signal button_code      : color_t := RED;
    signal button_valid     : std_logic := '0';

    -- FSM inputs / outputs
    signal answer_correct      : std_logic := '0';
    signal display_done        : std_logic := '0';
    signal timeout             : std_logic := '0';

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

    -- Simple sequence-memory model: 10 x 2-bit, asynchronous read.
    type color_memory_t is array (0 to 9) of color_t;
    signal color_memory : color_memory_t := (others => RED);
    signal memory_valid : std_logic_vector(9 downto 0) := (others => '0');
    signal random_code  : color_t := RED;
    signal seq_read_data  : color_t := RED;
    signal seq_read_valid : std_logic := '0';

    -- Simple score/level model.
    signal current_level : level_t := to_unsigned(1, level_t'length);
    signal score_model   : score_t := (others => '0');

    -- Display-completion model.
    signal display_done_reg : std_logic := '0';
    signal display_pending  : std_logic := '0';
    signal display_wait     : natural range 0 to 3 := 0;

    function color_for(index_value : natural) return color_t is
    begin
        case (index_value mod 4) is
            when 0      => return RED;
            when 1      => return BLUE;
            when 2      => return GREEN;
            when others => return YELLOW;
        end case;
    end function;

begin
    clk <= not clk after CLK_PERIOD / 2;
    display_done <= display_done_reg;

    ----------------------------------------------------------------------
    -- DUT 1: Button Controller
    ----------------------------------------------------------------------
    u_button_controller : entity work.button_controller
        generic map (
            DEBOUNCE_CYCLES => 3
        )
        port map (
            clk            => clk,
            rst            => rst,
            capture_enable => input_enable,
            btn_in         => buttons_raw,
            btn_code       => button_code,
            btn_valid      => button_valid
        );

    ----------------------------------------------------------------------
    -- DUT 2: Game FSM
    ----------------------------------------------------------------------
    u_game_fsm : entity work.game_fsm
        port map (
            clk                 => clk,
            rst                 => rst,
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

    ----------------------------------------------------------------------
    -- DUT 3: Answer Validator
    ----------------------------------------------------------------------
    u_answer_validator : entity work.answer_validator
        port map (
            enable_check => input_check_enable,
            btn_code     => checked_button_code,
            seq_data     => seq_read_data,
            seq_valid    => seq_read_valid,
            is_correct   => answer_correct,
            is_wrong     => open
        );

    ----------------------------------------------------------------------
    -- MODEL: Deterministic pseudo-random source.
    -- The generated order is RED, BLUE, GREEN, YELLOW, then repeats.
    ----------------------------------------------------------------------
    process(clk)
        variable random_index : natural range 0 to 9 := 0;
    begin
        if rising_edge(clk) then
            if rst = '1' or sequence_clear = '1' then
                random_index := 0;
                random_code <= RED;
            elsif random_next = '1' then
                random_code <= color_for(random_index);
                if random_index = 9 then
                    random_index := 0;
                else
                    random_index := random_index + 1;
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------------
    -- MODEL: Sequence memory with one asynchronous read port for validation.
    ----------------------------------------------------------------------
    process(clk)
        variable write_index : integer;
    begin
        if rising_edge(clk) then
            if rst = '1' or sequence_clear = '1' then
                color_memory <= (others => RED);
                memory_valid <= (others => '0');
            elsif sequence_write_en = '1' then
                write_index := to_integer(sequence_write_addr);
                if write_index >= 0 and write_index <= 9 then
                    color_memory(write_index) <= random_code;
                    memory_valid(write_index) <= '1';
                end if;
            end if;
        end if;
    end process;

    process(check_read_addr, color_memory, memory_valid)
        variable read_index : integer;
    begin
        read_index := to_integer(check_read_addr);
        if read_index >= 0 and read_index <= 9 then
            seq_read_data  <= color_memory(read_index);
            seq_read_valid <= memory_valid(read_index);
        else
            seq_read_data  <= RED;
            seq_read_valid <= '0';
        end if;
    end process;

    ----------------------------------------------------------------------
    -- MODEL: Display player. It reports display_done a few clocks after
    -- display_start. The actual LED playback is tested in a later system TB.
    ----------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                display_done_reg <= '0';
                display_pending  <= '0';
                display_wait     <= 0;
            else
                display_done_reg <= '0';

                if display_start = '1' then
                    display_pending <= '1';
                    display_wait    <= 2;
                elsif display_pending = '1' then
                    if display_wait = 0 then
                        display_done_reg <= '1';
                        display_pending  <= '0';
                    else
                        display_wait <= display_wait - 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------------
    -- MODEL: Score and level counters. This substitutes for score_counter
    -- while testing the FSM/input path in isolation.
    ----------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or game_reset = '1' then
                current_level <= to_unsigned(1, current_level'length);
                score_model   <= (others => '0');
            else
                if score_increment = '1' and score_model < to_unsigned(10, 4) then
                    score_model <= score_model + 1;
                end if;

                if level_increment = '1' and current_level < MAX_LEVEL then
                    current_level <= current_level + 1;
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------------
    -- TEST STIMULUS
    ----------------------------------------------------------------------
    stimulus : process
        procedure wait_clocks(constant count : positive) is
        begin
            for i in 1 to count loop
                wait until rising_edge(clk);
            end loop;
        end procedure;

        procedure wait_for_input_ready(constant max_cycles : positive) is
            variable ready : boolean := false;
        begin
            for i in 1 to max_cycles loop
                if input_enable = '1' then
                    ready := true;
                    exit;
                end if;
                wait until rising_edge(clk);
            end loop;
            assert ready
                report "TIMEOUT: FSM tidak mencapai WAIT_INPUT."
                severity failure;
        end procedure;

        procedure wait_for_status(
            constant expected_status : std_logic_vector(1 downto 0);
            constant max_cycles      : positive
        ) is
            variable reached : boolean := false;
        begin
            for i in 1 to max_cycles loop
                if game_status = expected_status then
                    reached := true;
                    exit;
                end if;
                wait until rising_edge(clk);
            end loop;
            assert reached
                report "TIMEOUT: FSM tidak mencapai game_status yang diharapkan."
                severity failure;
        end procedure;

        procedure press_color(constant code : color_t) is
        begin
            case code is
                when RED    => buttons_raw <= "0001";
                when BLUE   => buttons_raw <= "0010";
                when GREEN  => buttons_raw <= "0100";
                when YELLOW => buttons_raw <= "1000";
                when others => buttons_raw <= (others => '0');
            end case;

            -- Hold long enough for synchronizer + debounce + event capture.
            wait_clocks(12);
            buttons_raw <= (others => '0');

            -- Allow release to pass through synchronizer/debouncer and FSM.
            wait_clocks(12);
        end procedure;

        procedure pulse_restart is
        begin
            wait until falling_edge(clk);
            restart_pulse <= '1';
            wait until rising_edge(clk);
            wait until falling_edge(clk);
            restart_pulse <= '0';
        end procedure;

    begin
        report "START: Gaby's Enigma input/FSM simulation" severity note;

        -- Hardware reset
        rst <= '1';
        wait_clocks(5);
        wait until falling_edge(clk);
        rst <= '0';
        wait_clocks(3);

        ------------------------------------------------------------------
        -- TEST 1: Wrong answer must cause GAME OVER.
        -- Level 1 deterministic sequence is RED, so press BLUE.
        ------------------------------------------------------------------
        report "TEST 1: Wrong answer -> GAME_OVER" severity note;
        start_enable <= '1';
        wait_for_input_ready(300);
        assert current_level = to_unsigned(1, 4)
            report "Level awal bukan 1."
            severity failure;
        press_color(BLUE);
        wait_for_status("10", 100);
        assert game_over_req = '1'
            report "game_over_req tidak aktif setelah jawaban salah."
            severity failure;

        ------------------------------------------------------------------
        -- TEST 2: Restart must clear current score/sequence and restart.
        ------------------------------------------------------------------
        report "TEST 2: Restart from GAME_OVER" severity note;
        pulse_restart;
        wait_for_input_ready(300);
        assert current_level = to_unsigned(1, 4)
            report "Restart tidak mengembalikan level ke 1."
            severity failure;
        assert score_model = to_unsigned(0, 4)
            report "Restart tidak mengembalikan score ke 0."
            severity failure;

        ------------------------------------------------------------------
        -- TEST 3: Timeout must cause GAME OVER.
        ------------------------------------------------------------------
        report "TEST 3: Timeout -> GAME_OVER" severity note;
        wait until falling_edge(clk);
        timeout <= '1';
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        timeout <= '0';
        wait_for_status("10", 100);
        assert game_over_req = '1'
            report "game_over_req tidak aktif setelah timeout."
            severity failure;

        ------------------------------------------------------------------
        -- TEST 4: Difficulty is captured at game start, not changed live.
        ------------------------------------------------------------------
        report "TEST 4: Difficulty is latched at restart" severity note;
        hard_mode_switch <= '1';
        pulse_restart;
        wait_for_input_ready(300);
        assert difficulty_mode = '1'
            report "Hard mode tidak tertangkap saat restart."
            severity failure;
        hard_mode_switch <= '0';
        wait_clocks(3);
        assert difficulty_mode = '1'
            report "Difficulty aktif berubah ketika switch diganti di tengah game."
            severity failure;

        ------------------------------------------------------------------
        -- TEST 5: Complete all ten levels using the deterministic sequence.
        ------------------------------------------------------------------
        report "TEST 5: Correct sequence through Level 10 -> WIN" severity note;
        for level_number in 1 to 10 loop
            wait_for_input_ready(500);

            assert current_level = to_unsigned(level_number, 4)
                report "Current level tidak sesuai dengan iterasi test."
                severity failure;

            for sequence_index in 0 to level_number - 1 loop
                press_color(color_for(sequence_index));
            end loop;
        end loop;

        wait_for_status("11", 200);
        assert win_req = '1'
            report "win_req tidak aktif setelah Level 10."
            severity failure;
        assert score_model = to_unsigned(10, 4)
            report "Score akhir bukan 10 setelah menyelesaikan sepuluh level."
            severity failure;
        assert current_level = to_unsigned(10, 4)
            report "Current level akhir bukan 10."
            severity failure;

        ------------------------------------------------------------------
        -- TEST 6: Turning START off after WIN returns to IDLE.
        ------------------------------------------------------------------
        report "TEST 6: START OFF after WIN -> IDLE" severity note;
        start_enable <= '0';
        wait_clocks(3);
        assert game_status = "00"
            report "FSM tidak kembali ke IDLE ketika START dimatikan."
            severity failure;

        report "PASS: All Gaby's Enigma FSM/input-path tests passed." severity note;
        finish;
        wait;
    end process;

end architecture SIM;

-- Testbench for Gaby's Enigma game_fsm
-- VHDL-2008 recommended.
-- The testbench models the external level/score controller and manually
-- supplies display_done, button validation, and timeout events.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;
use std.env.all;

entity game_fsm_tb is
end entity game_fsm_tb;

architecture SIM of game_fsm_tb is

    constant CLK_PERIOD : time := 10 ns;

    signal clk                 : std_logic := '0';
    signal rst                 : std_logic := '1';

    -- Inputs from the mocked Input Controller
    signal start_enable        : std_logic := '0';
    signal restart_pulse       : std_logic := '0';
    signal hard_mode_switch    : std_logic := '0';
    signal button_valid        : std_logic := '0';
    signal answer_correct      : std_logic := '0';

    -- Inputs from other mocked subsystems
    signal display_done        : std_logic := '0';
    signal timeout             : std_logic := '0';
    signal current_level       : level_t := to_unsigned(1, 4);

    -- Outputs from the DUT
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

    signal timer_load          : std_logic;
    signal timer_run           : std_logic;

    signal score_increment     : std_logic;
    signal level_increment     : std_logic;

    signal difficulty_mode     : std_logic;

    signal game_over_req       : std_logic;
    signal win_req             : std_logic;
    signal game_status         : std_logic_vector(1 downto 0);

    -- Simple scoreboard model used only by this testbench.
    signal score_model         : score_t := (others => '0');

    -- Counts pulses to verify that score/level events occur exactly once.
    signal score_pulse_count   : natural := 0;
    signal level_pulse_count   : natural := 0;

    procedure wait_for_value(
        signal clk_i       : in std_logic;
        signal signal_i    : in std_logic;
        constant expected : in std_logic;
        constant label_i  : in string;
        constant max_cycles : in positive := 100
    ) is
    begin
        -- Check the current value first so a one-cycle Moore pulse is not
        -- missed when the caller arrives during its active half-cycle.
        if signal_i = expected then
            return;
        end if;

        for i in 0 to max_cycles loop
            wait until falling_edge(clk_i);
            if signal_i = expected then
                return;
            end if;
        end loop;

        assert false
            report "Timeout waiting for " & label_i
            severity failure;
    end procedure;

    procedure start_new_game(
        signal clk_i             : in std_logic;
        signal start_i           : out std_logic;
        signal game_reset_i      : in std_logic;
        signal sequence_clear_i  : in std_logic
    ) is
    begin
        wait until falling_edge(clk_i);
        start_i <= '1';

        wait_for_value(clk_i, game_reset_i, '1', "game_reset on start");
        assert sequence_clear_i = '1'
            report "sequence_clear must be HIGH during RESET_GAME"
            severity failure;

        wait_for_value(clk_i, game_reset_i, '0', "game_reset deassertion");
    end procedure;

    procedure prepare_level(
        signal clk_i              : in std_logic;
        signal random_next_i      : in std_logic;
        signal sequence_write_i   : in std_logic;
        signal sequence_addr_i    : in address_t;
        signal display_start_i    : in std_logic;
        signal display_length_i   : in level_t;
        signal display_done_o     : out std_logic;
        signal timer_load_i       : in std_logic;
        signal timer_run_i        : in std_logic;
        signal input_enable_i     : in std_logic;
        signal current_level_i    : in level_t;
        signal difficulty_i       : in std_logic;
        constant level_number    : in positive;
        constant expected_hard   : in std_logic
    ) is
        variable expected_addr : address_t;
    begin
        expected_addr := to_unsigned(level_number - 1, address_t'length);

        wait_for_value(clk_i, random_next_i, '1', "random_next");
        assert current_level_i = to_unsigned(level_number, level_t'length)
            report "current_level mismatch before sequence generation"
            severity failure;
        assert difficulty_i = expected_hard
            report "difficulty mode was not latched as expected"
            severity failure;

        wait_for_value(clk_i, random_next_i, '0', "random_next deassertion");

        wait_for_value(clk_i, sequence_write_i, '1', "sequence_write_en");
        assert sequence_addr_i = expected_addr
            report "Incorrect sequence write address"
            severity failure;
        wait_for_value(clk_i, sequence_write_i, '0', "sequence_write_en deassertion");

        wait_for_value(clk_i, display_start_i, '1', "display_start");
        assert display_length_i = to_unsigned(level_number, level_t'length)
            report "Incorrect display_length"
            severity failure;
        wait_for_value(clk_i, display_start_i, '0', "display_start deassertion");

        -- Simulate the Display Controller completing playback.
        wait until falling_edge(clk_i);
        display_done_o <= '1';
        wait until rising_edge(clk_i);
        display_done_o <= '0';

        wait_for_value(clk_i, timer_load_i, '1', "timer_load");
        wait_for_value(clk_i, timer_load_i, '0', "timer_load deassertion");
        wait_for_value(clk_i, input_enable_i, '1', "input_enable");

        assert timer_run_i = '1'
            report "timer_run must be HIGH while waiting for player input"
            severity failure;
    end procedure;

    procedure submit_answer(
        signal clk_i              : in std_logic;
        signal button_valid_o     : out std_logic;
        signal answer_correct_o   : out std_logic;
        signal input_check_i      : in std_logic;
        signal check_addr_i       : in address_t;
        constant input_index      : in address_t;
        constant is_correct       : in std_logic
    ) is
    begin
        -- Generate a one-clock button_valid pulse.
        wait until falling_edge(clk_i);
        button_valid_o <= '1';
        wait until rising_edge(clk_i);
        button_valid_o <= '0';

        -- Wait until the FSM enters CHECK_INPUT and exposes the read address.
        wait_for_value(clk_i, input_check_i, '1', "input_check_enable");
        assert check_addr_i = input_index
            report "FSM supplied an incorrect sequence read address"
            severity failure;

        -- The Input Controller's comparison result is modeled here.
        answer_correct_o <= is_correct;
        wait until rising_edge(clk_i);
        answer_correct_o <= '0';
    end procedure;

    procedure finish_nonfinal_level(
        signal clk_i             : in std_logic;
        signal score_increment_i : in std_logic;
        signal level_increment_i : in std_logic;
        signal current_level_i   : in level_t;
        constant expected_level  : in positive
    ) is
    begin
        wait_for_value(clk_i, score_increment_i, '1', "score_increment");
        wait_for_value(clk_i, score_increment_i, '0', "score_increment deassertion");
        wait_for_value(clk_i, level_increment_i, '1', "level_increment");
        wait_for_value(clk_i, level_increment_i, '0', "level_increment deassertion");

        assert current_level_i = to_unsigned(expected_level, level_t'length)
            report "Level counter model did not advance correctly"
            severity failure;
    end procedure;

begin

    -- 100 MHz simulation clock.
    clk <= not clk after CLK_PERIOD / 2;

    DUT : entity work.game_fsm
        port map (
            clk                 => clk,
            rst                 => rst,
            start_enable        => start_enable,
            restart_pulse       => restart_pulse,
            hard_mode_switch    => hard_mode_switch,
            button_valid        => button_valid,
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
            timer_load          => timer_load,
            timer_run           => timer_run,
            score_increment     => score_increment,
            level_increment     => level_increment,
            difficulty_mode     => difficulty_mode,
            game_over_req       => game_over_req,
            win_req             => win_req,
            game_status         => game_status
        );

    -- Mock the Score Controller's level and score registers.
    process(clk)
    begin
        if rising_edge(clk) then
            if (rst = '1') or (game_reset = '1') then
                current_level <= to_unsigned(1, level_t'length);
                score_model   <= (others => '0');
            else
                if level_increment = '1' then
                    if current_level < MAX_LEVEL then
                        current_level <= current_level + 1;
                    end if;
                end if;

                if score_increment = '1' then
                    score_model <= score_model + 1;
                end if;
            end if;
        end if;
    end process;

    -- Count single-cycle control pulses.
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                score_pulse_count <= 0;
                level_pulse_count <= 0;
            else
                if score_increment = '1' then
                    score_pulse_count <= score_pulse_count + 1;
                end if;

                if level_increment = '1' then
                    level_pulse_count <= level_pulse_count + 1;
                end if;
            end if;
        end if;
    end process;

    -- Main test sequence.
    stimulus : process
    begin
        ----------------------------------------------------------------
        -- Initial hardware reset
        ----------------------------------------------------------------
        rst <= '1';
        wait for 3 * CLK_PERIOD;
        wait until falling_edge(clk);
        rst <= '0';

        ----------------------------------------------------------------
        -- TEST 1: Wrong answer must cause GAME_OVER.
        -- Also verify that difficulty is latched at game start.
        ----------------------------------------------------------------
        hard_mode_switch <= '1';
        start_new_game(clk, start_enable, game_reset, sequence_clear);

        -- Change the physical switch after starting. The active game's
        -- difficulty output must retain the captured HARD setting.
        hard_mode_switch <= '0';

        prepare_level(
            clk, random_next, sequence_write_en, sequence_write_addr,
            display_start, display_length, display_done,
            timer_load, timer_run, input_enable, current_level,
            difficulty_mode, 1, '1'
        );

        submit_answer(
            clk, button_valid, answer_correct, input_check_enable,
            check_read_addr, to_unsigned(0, address_t'length), '0'
        );

        wait_for_value(clk, game_over_req, '1', "GAME_OVER after wrong answer");
        assert game_status = "10"
            report "game_status must be 10 during GAME_OVER"
            severity failure;
        assert input_enable = '0' and timer_run = '0'
            report "Input and timer must be disabled during GAME_OVER"
            severity failure;

        ----------------------------------------------------------------
        -- TEST 2: Restart from GAME_OVER, then timeout must cause GAME_OVER.
        ----------------------------------------------------------------
        wait until falling_edge(clk);
        restart_pulse <= '1';
        wait until rising_edge(clk);
        restart_pulse <= '0';

        wait_for_value(clk, game_reset, '1', "game_reset after restart");
        wait_for_value(clk, game_reset, '0', "game_reset deassertion after restart");

        prepare_level(
            clk, random_next, sequence_write_en, sequence_write_addr,
            display_start, display_length, display_done,
            timer_load, timer_run, input_enable, current_level,
            difficulty_mode, 1, '0'
        );

        wait until falling_edge(clk);
        timeout <= '1';
        wait until rising_edge(clk);
        timeout <= '0';

        wait_for_value(clk, game_over_req, '1', "GAME_OVER after timeout");
        assert game_status = "10"
            report "game_status must be 10 after timeout"
            severity failure;

        ----------------------------------------------------------------
        -- TEST 3: Restart and complete all ten levels successfully.
        ----------------------------------------------------------------
        wait until falling_edge(clk);
        restart_pulse <= '1';
        wait until rising_edge(clk);
        restart_pulse <= '0';

        wait_for_value(clk, game_reset, '1', "game_reset before win test");
        wait_for_value(clk, game_reset, '0', "game_reset deassertion before win test");

        for level_number in 1 to 10 loop

            prepare_level(
                clk, random_next, sequence_write_en, sequence_write_addr,
                display_start, display_length, display_done,
                timer_load, timer_run, input_enable, current_level,
                difficulty_mode, level_number, '0'
            );

            -- All answers are modeled as correct. The FSM must request
            -- sequence addresses 0 through level_number-1 in order.
            for input_number in 0 to level_number - 1 loop
                submit_answer(
                    clk, button_valid, answer_correct, input_check_enable,
                    check_read_addr,
                    to_unsigned(input_number, address_t'length),
                    '1'
                );
            end loop;

            if level_number < 10 then
                finish_nonfinal_level(
                    clk, score_increment, level_increment,
                    current_level, level_number + 1
                );
            else
                wait_for_value(clk, score_increment, '1', "final score_increment");
                wait_for_value(clk, score_increment, '0', "final score_increment deassertion");
                wait_for_value(clk, win_req, '1', "WIN state");

                assert game_status = "11"
                    report "game_status must be 11 during WIN"
                    severity failure;
                assert score_model = to_unsigned(10, score_t'length)
                    report "Final score must equal 10"
                    severity failure;
                assert current_level = to_unsigned(10, level_t'length)
                    report "Final current_level must equal 10"
                    severity failure;
            end if;

        end loop;

        assert score_pulse_count = 10
            report "score_increment must occur exactly 10 times"
            severity failure;
        assert level_pulse_count = 9
            report "level_increment must occur exactly 9 times"
            severity failure;

        report "PASS: game_fsm passed wrong-answer, timeout, restart, difficulty-latch, and 10-level WIN tests." severity note;

        -- Verify that turning START OFF returns the FSM to IDLE.
        wait until falling_edge(clk);
        start_enable <= '0';
        wait_for_value(clk, game_status(0), '0', "IDLE status bit 0");
        wait_for_value(clk, game_status(1), '0', "IDLE status bit 1");

        report "ALL GAME_FSM TESTS PASSED." severity note;
        stop;
        wait;
    end process;

    -- Watchdog: fail the simulation if the stimulus hangs.
    watchdog : process
    begin
        wait for 200 us;
        assert false
            report "Watchdog timeout: testbench did not complete"
            severity failure;
        wait;
    end process;

end architecture SIM;

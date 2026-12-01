-- Gaby's Enigma - Main Game FSM
-- Moore FSM. The FSM captures the one-cycle button event and its code
-- in WAIT_INPUT, then validates the held code during CHECK_INPUT.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity game_fsm is
    port (
        -- Clock and hardware reset
        clk                 : in  std_logic;
        rst                 : in  std_logic;

        -- Input Controller
        start_enable        : in  std_logic;
        restart_pulse       : in  std_logic;
        hard_mode_switch    : in  std_logic;
        button_valid        : in  std_logic;
        button_code         : in  color_t;

        -- Feedback from other modules
        answer_correct      : in  std_logic;
        display_done        : in  std_logic;
        timeout             : in  std_logic;
        current_level       : in  level_t;

        -- Sequence control
        game_reset          : out std_logic;
        sequence_clear      : out std_logic;
        random_next         : out std_logic;
        sequence_write_en   : out std_logic;
        sequence_write_addr : out address_t;

        -- Display control
        display_start       : out std_logic;
        display_length      : out level_t;

        -- Input/validation control
        input_enable        : out std_logic;
        input_check_enable  : out std_logic;
        check_read_addr     : out address_t;
        checked_button_code : out color_t;

        -- Timer control
        timer_load          : out std_logic;
        timer_run           : out std_logic;

        -- Score/level control
        score_increment     : out std_logic;
        level_increment     : out std_logic;

        -- Difficulty and game status
        difficulty_mode     : out std_logic;
        game_over_req       : out std_logic;
        win_req             : out std_logic;
        game_status         : out std_logic_vector(1 downto 0)
    );
end entity game_fsm;

architecture RTL of game_fsm is
    type state_t is (
        IDLE,
        RESET_GAME,
        REQUEST_RANDOM,
        STORE_COLOR,
        START_DISPLAY,
        WAIT_DISPLAY,
        START_INPUT_TIMER,
        WAIT_INPUT,
        CHECK_INPUT,
        LEVEL_COMPLETE,
        NEXT_LEVEL,
        GAME_OVER,
        WIN
    );

    signal state_reg        : state_t := IDLE;
    signal state_next       : state_t := IDLE;
    signal input_index_reg  : address_t := (others => '0');
    signal button_code_reg  : color_t := RED;
    signal difficulty_reg   : std_logic := '0';

    constant ONE_LEVEL : level_t := to_unsigned(1, level_t'length);
begin

    --------------------------------------------------------------------
    -- 1. State and data registers
    --------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state_reg       <= IDLE;
                input_index_reg <= (others => '0');
                button_code_reg <= RED;
                difficulty_reg  <= '0';
            else
                state_reg <= state_next;

                -- Capture the selected mode once, at the start of a game.
                if state_reg = RESET_GAME then
                    difficulty_reg  <= hard_mode_switch;
                    input_index_reg <= (others => '0');
                    button_code_reg <= RED;

                -- Start reading the new level from sequence index zero.
                elsif state_reg = START_INPUT_TIMER then
                    input_index_reg <= (others => '0');

                -- Capture the button code at the same clock edge that
                -- accepts button_valid and moves WAIT_INPUT -> CHECK_INPUT.
                elsif state_reg = WAIT_INPUT and button_valid = '1' then
                    button_code_reg <= button_code;

                -- Advance only after the validator confirms this input.
                elsif state_reg = CHECK_INPUT and answer_correct = '1' then
                    if input_index_reg < (current_level - ONE_LEVEL) then
                        input_index_reg <= input_index_reg + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    --------------------------------------------------------------------
    -- 2. Next-state logic
    --------------------------------------------------------------------
    process(
        state_reg,
        start_enable,
        restart_pulse,
        display_done,
        button_valid,
        timeout,
        answer_correct,
        current_level,
        input_index_reg
    )
    begin
        state_next <= state_reg;

        case state_reg is
            when IDLE =>
                if start_enable = '1' then
                    state_next <= RESET_GAME;
                end if;

            when RESET_GAME =>
                if start_enable = '1' then
                    state_next <= REQUEST_RANDOM;
                else
                    state_next <= IDLE;
                end if;

            when GAME_OVER | WIN =>
                if restart_pulse = '1' and start_enable = '1' then
                    state_next <= RESET_GAME;
                elsif start_enable = '0' then
                    state_next <= IDLE;
                end if;

            when others =>
                -- Highest priority: restart while the game is enabled.
                if restart_pulse = '1' and start_enable = '1' then
                    state_next <= RESET_GAME;

                -- Turning START off aborts the current game.
                elsif start_enable = '0' then
                    state_next <= IDLE;

                -- Timeout wins over an input event/check on the same cycle.
                elsif timeout = '1' and
                      (state_reg = WAIT_INPUT or state_reg = CHECK_INPUT) then
                    state_next <= GAME_OVER;

                else
                    case state_reg is
                        when REQUEST_RANDOM =>
                            state_next <= STORE_COLOR;

                        when STORE_COLOR =>
                            state_next <= START_DISPLAY;

                        when START_DISPLAY =>
                            state_next <= WAIT_DISPLAY;

                        when WAIT_DISPLAY =>
                            if display_done = '1' then
                                state_next <= START_INPUT_TIMER;
                            end if;

                        when START_INPUT_TIMER =>
                            state_next <= WAIT_INPUT;

                        when WAIT_INPUT =>
                            if button_valid = '1' then
                                state_next <= CHECK_INPUT;
                            end if;

                        when CHECK_INPUT =>
                            if answer_correct = '1' then
                                if input_index_reg = (current_level - ONE_LEVEL) then
                                    state_next <= LEVEL_COMPLETE;
                                else
                                    state_next <= WAIT_INPUT;
                                end if;
                            else
                                state_next <= GAME_OVER;
                            end if;

                        when LEVEL_COMPLETE =>
                            if current_level = MAX_LEVEL then
                                state_next <= WIN;
                            else
                                state_next <= NEXT_LEVEL;
                            end if;

                        when NEXT_LEVEL =>
                            state_next <= REQUEST_RANDOM;

                        when others =>
                            state_next <= IDLE;
                    end case;
                end if;
        end case;
    end process;

    --------------------------------------------------------------------
    -- 3. Moore output logic
    --------------------------------------------------------------------
    process(
        state_reg,
        current_level,
        input_index_reg,
        button_code_reg,
        difficulty_reg
    )
    begin
        -- Defaults prevent unintended latches and inactive controls.
        game_reset          <= '0';
        sequence_clear      <= '0';
        random_next         <= '0';
        sequence_write_en   <= '0';
        sequence_write_addr <= (others => '0');

        display_start       <= '0';
        display_length      <= (others => '0');

        input_enable        <= '0';
        input_check_enable  <= '0';
        check_read_addr     <= input_index_reg;
        checked_button_code <= button_code_reg;

        timer_load          <= '0';
        timer_run           <= '0';

        score_increment     <= '0';
        level_increment     <= '0';

        difficulty_mode     <= difficulty_reg;
        game_over_req       <= '0';
        win_req             <= '0';
        game_status         <= "01"; -- PLAYING by default

        case state_reg is
            when IDLE =>
                game_status <= "00";

            when RESET_GAME =>
                game_reset     <= '1';
                sequence_clear <= '1';

            when REQUEST_RANDOM =>
                random_next <= '1';

            when STORE_COLOR =>
                sequence_write_en <= '1';
                sequence_write_addr <= current_level - ONE_LEVEL;

            when START_DISPLAY =>
                display_start  <= '1';
                display_length <= current_level;

            when WAIT_DISPLAY =>
                null;

            when START_INPUT_TIMER =>
                timer_load <= '1';

            when WAIT_INPUT =>
                input_enable <= '1';
                timer_run    <= '1';

            when CHECK_INPUT =>
                input_check_enable <= '1';
                timer_run          <= '1';

            when LEVEL_COMPLETE =>
                score_increment <= '1';

            when NEXT_LEVEL =>
                level_increment <= '1';

            when GAME_OVER =>
                game_over_req <= '1';
                game_status   <= "10";

            when WIN =>
                win_req     <= '1';
                game_status <= "11";
        end case;
    end process;

end architecture RTL;

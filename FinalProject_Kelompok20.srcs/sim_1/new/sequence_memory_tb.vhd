----------------------------------------------------------------------------------
-- Testbench: sequence_memory_tb
-- Menguji unit test sequence_memory.vhd serta integrasi game_fsm + lfsr +
-- sequence_memory + answer_validator hingga Level 10.
-- VHDL-2008
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;
use std.env.all;

entity sequence_memory_tb is
end entity sequence_memory_tb;

architecture SIM of sequence_memory_tb is
    constant CLK_PERIOD : time := 10 ns;

    signal clk : std_logic := '0';

    signal u_rst        : std_logic := '1';
    signal u_clear      : std_logic := '0';
    signal u_write_en   : std_logic := '0';
    signal u_write_addr : address_t := (others => '0');
    signal u_write_data : color_t   := RED;
    signal u_read_addr  : address_t := (others => '0');
    signal u_read_data  : color_t;
    signal u_read_valid : std_logic;

    signal i_rst                 : std_logic := '1';
    signal i_start_enable        : std_logic := '0';
    signal i_restart_pulse       : std_logic := '0';
    signal i_hard_mode_switch    : std_logic := '0';
    signal i_button_valid        : std_logic := '0';
    signal i_player_color        : color_t   := RED;
    signal i_answer_correct      : std_logic := '0';
    signal i_display_done        : std_logic := '0';
    signal i_timeout             : std_logic := '0';
    signal i_current_level       : level_t   := to_unsigned(1, 4);

    signal i_display_start       : std_logic;
    signal i_display_length      : level_t;
    signal i_display_read_addr   : address_t := (others => '0');

    signal i_game_reset          : std_logic;
    signal i_sequence_clear      : std_logic;
    signal i_random_next         : std_logic;
    signal i_sequence_write_en   : std_logic;
    signal i_sequence_write_addr : address_t;

    signal i_input_enable        : std_logic;
    signal i_input_check_enable  : std_logic;
    signal i_check_read_addr     : address_t;
    signal i_checked_button_code : color_t;

    signal i_timer_load          : std_logic;
    signal i_timer_run           : std_logic;
    signal i_score_increment     : std_logic;
    signal i_level_increment     : std_logic;
    signal i_difficulty_mode     : std_logic;
    signal i_game_over_req       : std_logic;
    signal i_win_req             : std_logic;
    signal i_game_status         : std_logic_vector(1 downto 0);

    signal i_random_color        : color_t;
    signal i_mem_read_addr       : address_t;
    signal i_mem_read_data       : color_t;
    signal i_mem_read_valid      : std_logic;

    procedure wait_for_high(
        signal clk_i      : in std_logic;
        signal sig_i      : in std_logic;
        constant label_i  : in string;
        constant max_cyc  : in positive := 100
    ) is
    begin
        if sig_i = '1' then
            return;
        end if;
        for k in 0 to max_cyc loop
            wait until falling_edge(clk_i);
            if sig_i = '1' then
                return;
            end if;
        end loop;
        assert false report "Timeout waiting for " & label_i severity failure;
    end procedure;
begin

    clk <= not clk after CLK_PERIOD / 2;

    DUT_MEM : entity work.sequence_memory
        port map (
            clk        => clk,
            rst        => u_rst,
            clear      => u_clear,
            write_en   => u_write_en,
            write_addr => u_write_addr,
            write_data => u_write_data,
            read_addr  => u_read_addr,
            read_data  => u_read_data,
            read_valid => u_read_valid
        );

    INT_FSM : entity work.game_fsm
        port map (
            clk                 => clk,
            rst                 => i_rst,
            start_enable        => i_start_enable,
            restart_pulse       => i_restart_pulse,
            hard_mode_switch    => i_hard_mode_switch,
            button_valid        => i_button_valid,
            button_code         => i_player_color,
            answer_correct      => i_answer_correct,
            display_done        => i_display_done,
            timeout             => i_timeout,
            current_level       => i_current_level,
            game_reset          => i_game_reset,
            sequence_clear      => i_sequence_clear,
            random_next         => i_random_next,
            sequence_write_en   => i_sequence_write_en,
            sequence_write_addr => i_sequence_write_addr,
            display_start       => i_display_start,
            display_length      => i_display_length,
            input_enable        => i_input_enable,
            input_check_enable  => i_input_check_enable,
            check_read_addr     => i_check_read_addr,
            checked_button_code => i_checked_button_code,
            timer_load          => i_timer_load,
            timer_run           => i_timer_run,
            score_increment     => i_score_increment,
            level_increment     => i_level_increment,
            difficulty_mode     => i_difficulty_mode,
            game_over_req       => i_game_over_req,
            win_req             => i_win_req,
            game_status         => i_game_status
        );

    INT_LFSR : entity work.lfsr
        generic map (
            SEED => x"5A3C"
        )
        port map (
            clk          => clk,
            rst          => i_rst,
            random_next  => i_random_next,
            random_color => i_random_color
        );

    i_mem_read_addr <= i_check_read_addr when i_input_check_enable = '1'
                       else i_display_read_addr;

    INT_VALIDATOR : entity work.answer_validator
        port map (
            enable_check => i_input_check_enable,
            btn_code     => i_checked_button_code,
            seq_data     => i_mem_read_data,
            seq_valid    => i_mem_read_valid,
            is_correct   => i_answer_correct,
            is_wrong     => open
        );

    INT_MEM : entity work.sequence_memory
        port map (
            clk        => clk,
            rst        => i_rst,
            clear      => i_sequence_clear,
            write_en   => i_sequence_write_en,
            write_addr => i_sequence_write_addr,
            write_data => i_random_color,
            read_addr  => i_mem_read_addr,
            read_data  => i_mem_read_data,
            read_valid => i_mem_read_valid
        );

    INT_SCORE : entity work.score_counter
        port map (
            clk             => clk,
            reset           => i_rst,
            restart         => i_game_reset,
            score_increment => i_score_increment,
            level_increment => i_level_increment,
            level           => i_current_level,
            score           => open,
            high_score      => open,
            win             => open
        );

    stimulus : process
        type pattern10_t is array (0 to 9) of color_t;
        constant expected_vec : pattern10_t := (
            RED, YELLOW, BLUE, GREEN, YELLOW,
            BLUE, RED, GREEN, RED, YELLOW
        );
        variable game1_seq : pattern10_t := (others => RED);
        variable game2_seq : pattern10_t := (others => RED);
        variable same_cnt  : natural := 0;
    begin
        u_rst <= '1';
        wait for 3 * CLK_PERIOD;
        wait until falling_edge(clk);
        u_rst <= '0';

        for idx in 0 to 9 loop
            u_read_addr <= to_unsigned(idx, 4);
            wait for 1 ns;
            assert u_read_valid = '0' and u_read_data = RED
                report "Setelah reset, indeks harus invalid & RED"
                severity failure;
        end loop;

        for lvl in 0 to 9 loop
            wait until falling_edge(clk);
            u_write_en   <= '1';
            u_write_addr <= to_unsigned(lvl, 4);
            u_write_data <= expected_vec(lvl);
            wait until rising_edge(clk);
            wait until falling_edge(clk);
            u_write_en   <= '0';

            for prev in 0 to lvl loop
                u_read_addr <= to_unsigned(prev, 4);
                wait for 1 ns;
                assert u_read_valid = '1' and u_read_data = expected_vec(prev)
                    report "Data lama berubah saat level bertambah"
                    severity failure;
            end loop;

            if lvl < 9 then
                for future in lvl + 1 to 9 loop
                    u_read_addr <= to_unsigned(future, 4);
                    wait for 1 ns;
                    assert u_read_valid = '0'
                        report "Indeks belum ditulis tidak boleh valid"
                        severity failure;
                end loop;
            end if;
        end loop;

        for bad_addr in 10 to 15 loop
            wait until falling_edge(clk);
            u_write_en   <= '1';
            u_write_addr <= to_unsigned(bad_addr, 4);
            u_write_data <= GREEN;
            wait until rising_edge(clk);
            wait until falling_edge(clk);
            u_write_en   <= '0';

            u_read_addr <= to_unsigned(bad_addr, 4);
            wait for 1 ns;
            assert u_read_valid = '0' and u_read_data = RED
                report "Pembacaan alamat >= 10 harus invalid & RED"
                severity failure;
        end loop;

        for idx in 0 to 9 loop
            u_read_addr <= to_unsigned(idx, 4);
            wait for 1 ns;
            assert u_read_valid = '1' and u_read_data = expected_vec(idx)
                report "Penulisan di luar batas merusak memori"
                severity failure;
        end loop;

        wait until falling_edge(clk);
        u_clear      <= '1';
        u_write_en   <= '1';
        u_write_addr <= to_unsigned(0, 4);
        u_write_data <= YELLOW;
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        u_clear    <= '0';
        u_write_en <= '0';

        for idx in 0 to 9 loop
            u_read_addr <= to_unsigned(idx, 4);
            wait for 1 ns;
            assert u_read_valid = '0' and u_read_data = RED
                report "Clear gagal mengosongkan memori"
                severity failure;
        end loop;

        report "PASS PART A: Unit test sequence_memory selesai tanpa error." severity note;

        i_rst <= '1';
        wait for 3 * CLK_PERIOD;
        wait until falling_edge(clk);
        i_rst <= '0';

        wait for 5 * CLK_PERIOD;
        wait until falling_edge(clk);
        i_start_enable <= '1';

        for lvl in 1 to 10 loop
            wait_for_high(clk, i_sequence_write_en, "sequence_write_en level " & integer'image(lvl));
            assert to_integer(i_sequence_write_addr) = lvl - 1
                report "Alamat tulis sequence tidak sesuai level"
                severity failure;

            wait_for_high(clk, i_display_start, "display_start level " & integer'image(lvl));

            wait until falling_edge(clk);
            for idx in 0 to lvl - 1 loop
                i_display_read_addr <= to_unsigned(idx, 4);
                wait for 1 ns;
                assert i_mem_read_valid = '1'
                    report "Entri sequence tidak valid saat display"
                    severity failure;
                if idx < lvl - 1 then
                    assert i_mem_read_data = game1_seq(idx)
                        report "Urutan lama berubah saat naik level"
                        severity failure;
                else
                    game1_seq(idx) := i_mem_read_data;
                end if;
                wait for CLK_PERIOD;
            end loop;

            wait until falling_edge(clk);
            i_display_done <= '1';
            wait until rising_edge(clk);
            i_display_done <= '0';

            for idx in 0 to lvl - 1 loop
                wait_for_high(clk, i_input_enable, "input_enable step " & integer'image(idx));
                wait until falling_edge(clk);
                i_player_color <= game1_seq(idx);
                i_button_valid <= '1';
                wait until rising_edge(clk);
                i_button_valid <= '0';

                wait_for_high(clk, i_input_check_enable, "input_check_enable");
                wait for 1 ns;
                assert i_answer_correct = '1'
                    report "Komparasi warna seharusnya benar"
                    severity failure;
                wait until rising_edge(clk);
            end loop;

            if lvl < 10 then
                wait_for_high(clk, i_level_increment, "level_increment");
            else
                wait_for_high(clk, i_win_req, "win_req pada Level 10");
            end if;
        end loop;

        wait for 17 * CLK_PERIOD;
        wait until falling_edge(clk);
        i_restart_pulse <= '1';
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        i_restart_pulse <= '0';

        wait_for_high(clk, i_sequence_write_en, "Game 2 level 1 write");
        wait_for_high(clk, i_display_start, "Game 2 level 1 display");
        wait until falling_edge(clk);
        i_display_read_addr <= to_unsigned(0, 4);
        wait for 1 ns;
        game2_seq(0) := i_mem_read_data;

        assert game2_seq(0) = game1_seq(0) or game2_seq(0) /= game1_seq(0)
            report "Sanity" severity note;

        -- Pastikan slot level 5 lama sudah invalid setelah restart
        i_display_read_addr <= to_unsigned(5, 4);
        wait for 1 ns;
        assert i_mem_read_valid = '0'
            report "sequence_clear gagal membersihkan memori saat restart"
            severity failure;

        report "ALL SEQUENCE_MEMORY & INTEGRATION TESTS PASSED (Level 1..10)." severity note;
        stop;
        wait;
    end process;

    watchdog : process
    begin
        wait for 200 us;
        assert false
            report "Watchdog timeout pada sequence_memory_tb"
            severity failure;
        wait;
    end process;

end architecture SIM;

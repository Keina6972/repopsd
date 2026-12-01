----------------------------------------------------------------------------------
-- Testbench: lfsr_tb
-- Menguji modul lfsr.vhd (Random Generator 2-bit warna)
-- VHDL-2008
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;
use std.env.all;

entity lfsr_tb is
end entity lfsr_tb;

architecture SIM of lfsr_tb is
    constant CLK_PERIOD : time := 10 ns;

    signal clk             : std_logic := '0';
    signal rst             : std_logic := '1';
    signal random_next     : std_logic := '0';
    signal random_color    : color_t;

    signal rst_zero        : std_logic := '1';
    signal next_zero       : std_logic := '0';
    signal color_zero_seed : color_t;

    function color_to_index(c : color_t) return natural is
    begin
        case c is
            when RED    => return 0;
            when BLUE   => return 1;
            when GREEN  => return 2;
            when YELLOW => return 3;
            when others => return 0;
        end case;
    end function;
begin

    clk <= not clk after CLK_PERIOD / 2;

    DUT : entity work.lfsr
        generic map (
            SEED => x"ACE1"
        )
        port map (
            clk          => clk,
            rst          => rst,
            random_next  => random_next,
            random_color => random_color
        );

    DUT_ZERO_SEED : entity work.lfsr
        generic map (
            SEED => x"0000"
        )
        port map (
            clk          => clk,
            rst          => rst_zero,
            random_next  => next_zero,
            random_color => color_zero_seed
        );

    stimulus : process
        type count_arr_t is array (0 to 3) of natural;
        type seq10_t is array (0 to 9) of color_t;

        variable counts       : count_arr_t := (others => 0);
        variable held_color   : color_t;
        variable seq_game1    : seq10_t;
        variable seq_game2    : seq10_t;
        variable same_count   : natural := 0;
        variable nonzero_seen : boolean := false;
    begin
        rst         <= '1';
        rst_zero    <= '1';
        random_next <= '0';
        next_zero   <= '0';
        wait for 3 * CLK_PERIOD;
        wait until falling_edge(clk);
        rst      <= '0';
        rst_zero <= '0';

        held_color := random_color;
        for i in 1 to 10 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            assert random_color = held_color
                report "random_color tidak boleh berubah saat random_next = '0'"
                severity failure;
        end loop;

        for i in 1 to 20 loop
            wait until falling_edge(clk);
            next_zero <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            if color_zero_seed /= "00" then
                nonzero_seen := true;
            end if;
        end loop;
        wait until falling_edge(clk);
        next_zero <= '0';
        assert nonzero_seen
            report "LFSR dengan SEED=0x0000 terjebak pada all-zero"
            severity failure;

        for step in 0 to 9 loop
            wait until falling_edge(clk);
            random_next <= '1';
            wait until rising_edge(clk);
            wait until falling_edge(clk);
            random_next <= '0';

            held_color := random_color;
            assert (held_color = RED) or (held_color = BLUE) or
                   (held_color = GREEN) or (held_color = YELLOW)
                report "Output random_color mengandung nilai non-biner"
                severity failure;
            seq_game1(step) := held_color;

            for w in 1 to 7 loop
                wait until rising_edge(clk);
                wait for 1 ns;
                assert random_color = held_color
                    report "random_color berubah saat random_next = '0' setelah capture"
                    severity failure;
            end loop;
        end loop;

        wait for 23 * CLK_PERIOD;
        for step in 0 to 9 loop
            wait until falling_edge(clk);
            random_next <= '1';
            wait until rising_edge(clk);
            wait until falling_edge(clk);
            random_next <= '0';
            seq_game2(step) := random_color;
            wait for 11 * CLK_PERIOD;
        end loop;

        same_count := 0;
        for i in 0 to 9 loop
            if seq_game1(i) = seq_game2(i) then
                same_count := same_count + 1;
            end if;
        end loop;
        assert same_count < 10
            report "Urutan game 1 dan game 2 identik seluruhnya"
            severity failure;

        counts := (others => 0);
        for i in 1 to 1000 loop
            wait until falling_edge(clk);
            random_next <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            counts(color_to_index(random_color)) := counts(color_to_index(random_color)) + 1;
        end loop;
        wait until falling_edge(clk);
        random_next <= '0';

        report "Distribusi 1000 sampel -> RED=" & integer'image(counts(0)) &
               ", BLUE=" & integer'image(counts(1)) &
               ", GREEN=" & integer'image(counts(2)) &
               ", YELLOW=" & integer'image(counts(3)) severity note;

        for c in 0 to 3 loop
            assert counts(c) >= 180 and counts(c) <= 320
                report "Distribusi warna LFSR terlalu timpang pada indeks " & integer'image(c)
                severity failure;
        end loop;

        report "ALL LFSR TESTS PASSED." severity note;
        stop;
        wait;
    end process;

    watchdog : process
    begin
        wait for 100 us;
        assert false
            report "Watchdog timeout pada lfsr_tb"
            severity failure;
        wait;
    end process;

end architecture SIM;

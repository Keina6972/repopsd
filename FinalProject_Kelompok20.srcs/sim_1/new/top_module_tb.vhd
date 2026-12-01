----------------------------------------------------------------------------------
-- Testbench: top_module_tb
-- Menguji integrasi penuh top_module.vhd (seluruh subsistem dari tombol fisik
-- hingga LED, 7-segment, dan buzzer) termasuk:
--   1. Wrong answer -> game_over_led = '1'
--   2. Restart -> permainan kembali ke Level 1
--   3. Timeout -> game_over_led = '1'
--   4. Bermain penuh Level 1..10 dengan membaca LED playback aktual -> win_led = '1'
-- VHDL-2008
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;
use std.env.all;

entity top_module_tb is
end entity top_module_tb;

architecture SIM of top_module_tb is
    constant CLK_PERIOD : time := 10 ns;

    signal clk           : std_logic := '0';
    signal sw            : std_logic_vector(3 downto 0) := "1000"; -- sw(3)=rst aktif awal
    signal btn           : std_logic_vector(3 downto 0) := (others => '0');
    signal led           : std_logic_vector(3 downto 0);
    signal win_led       : std_logic;
    signal game_over_led : std_logic;
    signal seg           : std_logic_vector(6 downto 0);
    signal digit_select  : std_logic_vector(3 downto 0);
    signal buzzer        : std_logic;

    function led_to_btn(l : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        return l; -- Mapping 1:1 (led(0)=RED=btn(0) .. led(3)=YELLOW=btn(3))
    end function;
begin

    clk <= not clk after CLK_PERIOD / 2;

    -- Gunakan generic dipercepat untuk simulasi penuh Level 1..10 + timeout
    DUT : entity work.top_module
        generic map (
            CLK_FREQ_HZ      => 40,
            SCAN_FREQ_HZ     => 10,
            DEBOUNCE_CYCLES  => 2,
            ON_CYCLES_NORMAL => 12,
            ON_CYCLES_HARD   => 6,
            GAP_CYCLES       => 4,
            FEEDBACK_CYCLES  => 4,
            ECHO_CYCLES      => 4
        )
        port map (
            clk           => clk,
            sw            => sw,
            btn           => btn,
            led           => led,
            win_led       => win_led,
            game_over_led => game_over_led,
            seg           => seg,
            digit_select  => digit_select,
            buzzer        => buzzer
        );

    stimulus : process
        type led_seq_t is array (0 to 9) of std_logic_vector(3 downto 0);
        variable observed_seq : led_seq_t := (others => "0000");

        procedure wait_clocks(constant n : positive) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk);
            end loop;
        end procedure;

        procedure capture_playback(constant len : positive) is
            variable seen : boolean;
        begin
            for idx in 0 to len - 1 loop
                seen := false;
                for k in 1 to 100 loop
                    wait until rising_edge(clk);
                    if led /= "0000" then
                        observed_seq(idx) := led;
                        seen := true;
                        exit;
                    end if;
                end loop;
                assert seen
                    report "TIMEOUT menunggu LED playback indeks " & integer'image(idx)
                    severity failure;

                -- Tunggu hingga masuk gap (led kembali mati)
                seen := false;
                for k in 1 to 50 loop
                    wait until rising_edge(clk);
                    if led = "0000" then
                        seen := true;
                        exit;
                    end if;
                end loop;
                assert seen
                    report "TIMEOUT menunggu jeda antar LED"
                    severity failure;
            end loop;
            wait_clocks(4);
        end procedure;

        procedure press_btn(constant mask : std_logic_vector(3 downto 0)) is
        begin
            wait until falling_edge(clk);
            btn <= mask;
            wait_clocks(6);
            wait until falling_edge(clk);
            btn <= "0000";
            wait_clocks(4);
        end procedure;

        procedure do_restart is
        begin
            wait until falling_edge(clk);
            sw(2) <= '1';
            wait_clocks(5);
            wait until falling_edge(clk);
            sw(2) <= '0';
            wait_clocks(2);
        end procedure;
    begin
        -- Reset awal
        sw <= "1000"; -- rst=1
        wait_clocks(6);
        wait until falling_edge(clk);
        sw <= "0000";
        wait_clocks(4);

        ----------------------------------------------------------------
        -- TEST 1: Jawaban salah harus menyalakan game_over_led
        ----------------------------------------------------------------
        wait until falling_edge(clk);
        sw(0) <= '1'; -- start_enable = 1
        capture_playback(1);

        -- Tekan tombol yang berbeda dari observed_seq(0)
        if observed_seq(0) = "0001" then
            press_btn("0010");
        else
            press_btn("0001");
        end if;
        wait_clocks(6);
        assert game_over_led = '1' and win_led = '0'
            report "game_over_led harus aktif setelah jawaban salah"
            severity failure;

        ----------------------------------------------------------------
        -- TEST 2: Restart dan biarkan timeout -> game_over_led
        ----------------------------------------------------------------
        do_restart;
        assert game_over_led = '0'
            report "game_over_led harus mati setelah restart"
            severity failure;
        capture_playback(1);

        -- Level 1 normal = 5 detik * 40 siklus = 200 siklus
        wait_clocks(250);
        assert game_over_led = '1'
            report "game_over_led harus aktif setelah timeout"
            severity failure;

        ----------------------------------------------------------------
        -- TEST 3: Restart dan selesaikan penuh Level 1..10 -> win_led = '1'
        ----------------------------------------------------------------
        do_restart;
        for lvl in 1 to 10 loop
            capture_playback(lvl);
            for idx in 0 to lvl - 1 loop
                press_btn(led_to_btn(observed_seq(idx)));
            end loop;
        end loop;

        wait_clocks(6);
        assert win_led = '1' and game_over_led = '0'
            report "win_led harus aktif setelah menyelesaikan Level 10"
            severity failure;

        report "ALL TOP_MODULE SYSTEM TESTS PASSED." severity note;
        stop;
        wait;
    end process;

    watchdog : process
    begin
        wait for 500 us;
        assert false
            report "Watchdog timeout pada top_module_tb"
            severity failure;
        wait;
    end process;

end architecture SIM;

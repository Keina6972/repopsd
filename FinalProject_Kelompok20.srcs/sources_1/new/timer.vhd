----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 11/27/2026 04:00:08 AM
-- Design Name: 
-- Module Name: timer - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity timer is
    generic (
        CLK_FREQ : positive := 125_000_000
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        load_timer   : in  std_logic;
        enable_timer : in  std_logic;
        hard_mode    : in  std_logic;
        level        : in  level_t;

        time_left    : out timer_t;
        timeout      : out std_logic
    );
end timer;

architecture Behavioral of timer is

    -- Counter untuk menghasilkan interval 1 detik
    signal clk_counter : integer range 0 to CLK_FREQ - 1 := 0;

    -- Register penyimpanan sisa waktu
    signal time_reg : timer_t := (others => '0');

    -- Register status timeout
    signal timeout_reg : std_logic := '0';

begin

    process(clk)
        variable initial_time : integer;
        variable current_level : integer;
    begin
        if rising_edge(clk) then

            -- Reset seluruh sistem timer
            if reset = '1' then
                clk_counter <= 0;
                time_reg <= (others => '0');
                timeout_reg <= '0';

            -- Memuat waktu awal berdasarkan level
            elsif load_timer = '1' then

                current_level := to_integer(level);

                -- Membatasi level dari 1 sampai 10
                if current_level < 1 then
                    current_level := 1;
                elsif current_level > 10 then
                    current_level := 10;
                end if;

                -- Waktu Normal Mode
                initial_time := 4 + current_level;

                -- Hard Mode mengurangi waktu 2 detik
                if hard_mode = '1' then
                    initial_time := initial_time - 2;
                end if;

                time_reg <= to_unsigned(
                    initial_time, timer_t'length
                );

                clk_counter <= 0;
                timeout_reg <= '0';

            -- Countdown timer
            elsif enable_timer = '1' then

                if time_reg > 0 then

                    -- Satu detik telah berlalu
                    if clk_counter = CLK_FREQ - 1 then
                        clk_counter <= 0;

                        -- Mengurangi sisa waktu
                        time_reg <= time_reg - 1;

                        -- Mengaktifkan timeout saat waktu habis
                        if time_reg = 1 then
                            timeout_reg <= '1';
                        end if;

                    else
                        clk_counter <= clk_counter + 1;
                    end if;

                end if;

            end if;

        end if;
    end process;

    -- Output timer
    time_left <= time_reg;
    timeout <= timeout_reg;

end Behavioral;

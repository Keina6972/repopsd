----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 11/27/2026 04:00:08 AM
-- Design Name: 
-- Module Name: score_counter - Behavioral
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

entity score_counter is
    port (
        clk            : in  std_logic;
        reset          : in  std_logic;
        restart        : in  std_logic;
        level_complete : in  std_logic;

        level          : out level_t;
        score          : out score_t;
        high_score     : out score_t;
        win            : out std_logic
    );
end score_counter;

architecture Behavioral of score_counter is

    -- Register level, dimulai dari level 1
    signal level_reg : level_t := to_unsigned(1, 4);

    -- Register skor pemain
    signal score_reg : score_t := (others => '0');

    -- Register skor tertinggi
    signal high_score_reg : score_t := (others => '0');

    -- Register status kemenangan
    signal win_reg : std_logic := '0';

    -- Penyimpanan status level_complete sebelumnya
    signal prev_complete : std_logic := '0';

begin

    process(clk)
        variable next_score : score_t;
    begin
        if rising_edge(clk) then

            -- Menyimpan kondisi sebelumnya
            prev_complete <= level_complete;

            -- Reset atau restart permainan
            if reset = '1' or restart = '1' then

                level_reg <= to_unsigned(1, 4);
                score_reg <= (others => '0');
                win_reg <= '0';

                -- High score tidak direset

            -- Level berhasil diselesaikan
            elsif level_complete = '1'
                and prev_complete = '0'
                and win_reg = '0' then

                -- Menambah skor sebanyak satu poin
                next_score := score_reg + 1;
                score_reg <= next_score;

                -- Memperbarui high score
                if next_score > high_score_reg then
                    high_score_reg <= next_score;
                end if;

                -- Memeriksa apakah level terakhir selesai
                if level_reg = MAX_LEVEL then

                    -- Pemain memenangkan permainan
                    win_reg <= '1';

                else

                    -- Berpindah ke level berikutnya
                    level_reg <= level_reg + 1;

                end if;

            end if;

        end if;
    end process;

    -- Menghubungkan register dengan output
    level <= level_reg;
    score <= score_reg;
    high_score <= high_score_reg;
    win <= win_reg;

end Behavioral;

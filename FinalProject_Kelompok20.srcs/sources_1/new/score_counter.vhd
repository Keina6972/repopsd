----------------------------------------------------------------------------------
-- Module Name: score_counter - Behavioral
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Description:
--   Mengelola level aktif (1..MAX_LEVEL), skor permainan (0..10), high score
--   (dipertahankan saat restart, direset hanya saat hardware reset), dan win.
--   Terhubung langsung dengan sinyal score_increment dan level_increment dari game_fsm.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity score_counter is
    port (
        clk             : in  std_logic;
        reset           : in  std_logic;
        restart         : in  std_logic;
        score_increment : in  std_logic;
        level_increment : in  std_logic;

        level           : out level_t;
        score           : out score_t;
        high_score      : out score_t;
        win             : out std_logic
    );
end score_counter;

architecture Behavioral of score_counter is
    constant ONE_LEVEL : level_t := to_unsigned(1, level_t'length);

    signal level_reg      : level_t := ONE_LEVEL;
    signal score_reg      : score_t := (others => '0');
    signal high_score_reg : score_t := (others => '0');
    signal win_reg        : std_logic := '0';

    signal prev_score_inc : std_logic := '0';
    signal prev_level_inc : std_logic := '0';
begin

    process(clk)
        variable next_score : score_t;
    begin
        if rising_edge(clk) then
            if reset = '1' then
                level_reg      <= ONE_LEVEL;
                score_reg      <= (others => '0');
                high_score_reg <= (others => '0');
                win_reg        <= '0';
                prev_score_inc <= '0';
                prev_level_inc <= '0';
            elsif restart = '1' then
                -- High score tetap dipertahankan saat game di-restart
                level_reg      <= ONE_LEVEL;
                score_reg      <= (others => '0');
                win_reg        <= '0';
                prev_score_inc <= '0';
                prev_level_inc <= '0';
            else
                prev_score_inc <= score_increment;
                prev_level_inc <= level_increment;

                if (score_increment = '1') and (prev_score_inc = '0') and (win_reg = '0') then
                    if score_reg < MAX_LEVEL then
                        next_score := score_reg + 1;
                        score_reg <= next_score;
                        if next_score > high_score_reg then
                            high_score_reg <= next_score;
                        end if;
                    end if;

                    if level_reg = MAX_LEVEL then
                        win_reg <= '1';
                    end if;
                end if;

                if (level_increment = '1') and (prev_level_inc = '0') and (win_reg = '0') then
                    if level_reg < MAX_LEVEL then
                        level_reg <= level_reg + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    level      <= level_reg;
    score      <= score_reg;
    high_score <= high_score_reg;
    win        <= win_reg;

end Behavioral;

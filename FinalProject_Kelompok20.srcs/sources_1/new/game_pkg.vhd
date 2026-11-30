library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package game_pkg is
    -- Representasi warna dengan 2 bit
    subtype color_t is std_logic_vector(1 downto 0);
    constant RED    : color_t := "00";
    constant BLUE   : color_t := "01";
    constant GREEN  : color_t := "10";
    constant YELLOW : color_t := "11";

    -- Angka yang digunakan untuk level, score, address, dan timer
    subtype level_t   is unsigned(3 downto 0); 
    subtype score_t   is unsigned(3 downto 0); 
    subtype address_t is unsigned(3 downto 0); 
    subtype timer_t   is unsigned(4 downto 0); 

    constant MAX_LEVEL  : level_t := to_unsigned(10, 4);
    constant SEQ_LENGTH : positive := 10;
end package game_pkg;

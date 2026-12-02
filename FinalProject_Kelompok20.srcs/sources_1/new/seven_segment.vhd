library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity seven_segment is
    generic (
        ACTIVE_LOW : boolean := true
    );

    port (
        digit  : in  std_logic_vector(3 downto 0);
        seg    : out std_logic_vector(6 downto 0)
    );
end seven_segment;

architecture Behavioral of seven_segment is

    signal seg_data : std_logic_vector(6 downto 0);

begin

    process(digit)
    begin

        case digit is

            when "0000" => seg_data <= "1111110"; -- 0
            when "0001" => seg_data <= "0110000"; -- 1
            when "0010" => seg_data <= "1101101"; -- 2
            when "0011" => seg_data <= "1111001"; -- 3
            when "0100" => seg_data <= "0110011"; -- 4
            when "0101" => seg_data <= "1011011"; -- 5
            when "0110" => seg_data <= "1011111"; -- 6
            when "0111" => seg_data <= "1110000"; -- 7
            when "1000" => seg_data <= "1111111"; -- 8
            when "1001" => seg_data <= "1111011"; -- 9

            when others => seg_data <= "0000000";

        end case;

    end process;

    -- Common-anode: segmen menyala saat output LOW.
    seg <= not seg_data when ACTIVE_LOW else seg_data;

end Behavioral;

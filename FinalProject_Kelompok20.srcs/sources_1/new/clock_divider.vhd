library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity clock_divider is
    generic (
        CLK_FREQ_HZ : integer := 125000000;
        SCAN_FREQ_HZ : integer := 1000
    );

    port (
        clk          : in  std_logic;
        reset        : in  std_logic;

        scan_tick    : out std_logic;
        one_sec_tick : out std_logic
    );
end clock_divider;

architecture Behavioral of clock_divider is

    constant SCAN_COUNT_MAX : integer :=
        CLK_FREQ_HZ / SCAN_FREQ_HZ;

    signal scan_counter : integer range 0 to SCAN_COUNT_MAX - 1 := 0;

    signal sec_counter : integer range 0 to CLK_FREQ_HZ - 1 := 0;

    signal scan_tick_reg : std_logic := '0';
    signal sec_tick_reg  : std_logic := '0';

begin

    process(clk)
    begin
        if rising_edge(clk) then

            if reset = '1' then

                scan_counter <= 0;
                sec_counter <= 0;

                scan_tick_reg <= '0';
                sec_tick_reg <= '0';

            else

                -- Scan tick generator
                if scan_counter = SCAN_COUNT_MAX - 1 then
                    scan_counter <= 0;
                    scan_tick_reg <= '1';
                else
                    scan_counter <= scan_counter + 1;
                    scan_tick_reg <= '0';
                end if;

                -- One second tick generator
                if sec_counter = CLK_FREQ_HZ - 1 then
                    sec_counter <= 0;
                    sec_tick_reg <= '1';
                else
                    sec_counter <= sec_counter + 1;
                    sec_tick_reg <= '0';
                end if;

            end if;
        end if;
    end process;

    scan_tick <= scan_tick_reg;
    one_sec_tick <= sec_tick_reg;

end Behavioral;

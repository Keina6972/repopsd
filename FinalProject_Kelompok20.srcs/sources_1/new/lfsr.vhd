----------------------------------------------------------------------------------
-- Module Name: lfsr - RTL
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Target Devices: Digilent Zybo Z7-10 (xc7z010clg400-1)
-- Description:
--   Pseudo-random 2-bit color generator menggunakan 16-bit Fibonacci LFSR
--   (polinomial primitif: x^16 + x^14 + x^13 + x^11 + 1, periode 65.535).
--
--   Arsitektur:
--   - Register geser 16-bit (lfsr_reg) berjalan kontinu setiap rising_edge(clk)
--     saat rst = '0' (dengan proteksi anti-lockup jika bernilai 0x0000).
--   - Ketika random_next = '1' (dipicu oleh game_fsm pada state REQUEST_RANDOM),
--     keluaran 2-bit random_color menangkap pasangan bit non-berdekatan
--     lfsr_reg(15) & lfsr_reg(7) dan menahannya stabil hingga permintaan
--     berikutnya (stabil selama state STORE_COLOR).
--   - Representasi 2-bit warna mengikuti work.game_pkg:
--       "00" = RED, "01" = BLUE, "10" = GREEN, "11" = YELLOW
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.game_pkg.ALL;

entity lfsr is
    generic (
        SEED : std_logic_vector(15 downto 0) := x"ACE1"
    );
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        random_next  : in  std_logic;
        random_color : out color_t
    );
end entity lfsr;

architecture RTL of lfsr is
    constant FALLBACK_SEED : std_logic_vector(15 downto 0) := x"ACE1";

    function sanitize_seed(s : std_logic_vector(15 downto 0)) return std_logic_vector is
    begin
        if s = x"0000" then
            return FALLBACK_SEED;
        else
            return s;
        end if;
    end function sanitize_seed;

    constant SAFE_SEED : std_logic_vector(15 downto 0) := sanitize_seed(SEED);

    signal lfsr_reg  : std_logic_vector(15 downto 0) := SAFE_SEED;
    signal color_reg : color_t := SAFE_SEED(15) & SAFE_SEED(7);
begin

    process (clk)
        variable feedback : std_logic;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                lfsr_reg  <= SAFE_SEED;
                color_reg <= SAFE_SEED(15) & SAFE_SEED(7);
            else
                -- Anti-lockup: LFSR tidak boleh terjebak di state all-zero
                if lfsr_reg = x"0000" then
                    lfsr_reg <= SAFE_SEED;
                else
                    -- Tap polinomial maksimal 16-bit: bit 16, 14, 13, 11 (indeks 15, 13, 12, 10)
                    feedback := lfsr_reg(15) xor lfsr_reg(13) xor lfsr_reg(12) xor lfsr_reg(10);
                    lfsr_reg <= lfsr_reg(14 downto 0) & feedback;
                end if;

                -- Tangkap 2-bit warna baru saat diminta oleh game_fsm (REQUEST_RANDOM)
                -- Menggunakan bit non-berdekatan (15 dan 7) untuk menghindari korelasi antar siklus
                if random_next = '1' then
                    color_reg <= lfsr_reg(15) & lfsr_reg(7);
                end if;
            end if;
        end if;
    end process;

    random_color <= color_reg;

end architecture RTL;

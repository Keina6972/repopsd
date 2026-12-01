----------------------------------------------------------------------------------
-- Module Name: sequence_memory - RTL
-- Project Name: FinalProject_Kelompok20 (Gaby's Enigma - Simon Says)
-- Target Devices: Digilent Zybo Z7-10 (xc7z010clg400-1)
-- Description:
--   Memori urutan warna untuk menyimpan kombinasi warna hingga Level 10
--   (SEQ_LENGTH = 10 entri, indeks 0..9, masing-masing 2-bit color_t).
--
--   Fitur utama:
--   - Penulisan sinkron per indeks (write_en = '1') pada rising_edge(clk),
--     sehingga penambahan warna baru pada level N (alamat N-1) tidak mengubah
--     atau menghapus urutan lama pada indeks 0..N-2.
--   - Clear sinkron (rst = '1' atau clear = '1') untuk mereset memori di awal
--     permainan baru (state RESET_GAME pada game_fsm).
--   - Pembacaan asinkron/kombinasional berdasarkan read_addr agar data warna
--     langsung tersedia pada siklus yang sama saat state CHECK_INPUT di game_fsm
--     maupun saat pemutaran urutan oleh display_controller.
--   - Pelacakan validitas tiap indeks (valid_reg -> read_valid) dan proteksi
--     batas alamat (0..SEQ_LENGTH-1) agar urutan tetap valid hingga Level 10.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.game_pkg.ALL;

entity sequence_memory is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        clear      : in  std_logic;
        write_en   : in  std_logic;
        write_addr : in  address_t;
        write_data : in  color_t;
        read_addr  : in  address_t;
        read_data  : out color_t;
        read_valid : out std_logic
    );
end entity sequence_memory;

architecture RTL of sequence_memory is
    type seq_array_t is array (0 to SEQ_LENGTH - 1) of color_t;

    signal mem_reg   : seq_array_t := (others => RED);
    signal valid_reg : std_logic_vector(0 to SEQ_LENGTH - 1) := (others => '0');
begin

    -- Penulisan sinkron dan clear memori
    process (clk)
        variable w_idx : integer range 0 to 15;
    begin
        if rising_edge(clk) then
            if (rst = '1') or (clear = '1') then
                mem_reg   <= (others => RED);
                valid_reg <= (others => '0');
            elsif write_en = '1' then
                w_idx := to_integer(write_addr);
                if w_idx < SEQ_LENGTH then
                    mem_reg(w_idx)   <= write_data;
                    valid_reg(w_idx) <= '1';
                end if;
            end if;
        end if;
    end process;

    -- Pembacaan kombinasional sesuai indeks agar valid dalam 1 siklus CHECK_INPUT
    process (mem_reg, valid_reg, read_addr)
        variable r_idx : integer range 0 to 15;
    begin
        r_idx := to_integer(read_addr);
        if r_idx < SEQ_LENGTH then
            read_data  <= mem_reg(r_idx);
            read_valid <= valid_reg(r_idx);
        else
            read_data  <= RED;
            read_valid <= '0';
        end if;
    end process;

end architecture RTL;

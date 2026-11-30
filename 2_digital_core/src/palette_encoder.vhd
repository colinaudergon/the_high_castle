--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : palette_encoder.vhd
-- Author       : CA
-- Date         : 2026-11-30
--
-- Description  :
--      Output palette encoder
--      
--
-- Inputs       :
--      data_in   : 3-bit input vector.
--      palette_select : 3-bit selection signal.
--
-- Outputs      :
--      data_out  : Selected output bit.
--
-- Dependencies :
--      IEEE.STD_LOGIC_1164
--      IEEE.NUMERIC_STD (if required)
--      mux8
--
-- Target       : Digilent Zybo Z7 (Zynq-7000)
-- Tool         : Xilinx Vivado
--
-- Revision History:
--      2026-11-30  Initial version
--
--------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.all;

entity palette_encoder is
    generic (
        DATA_WIDTH : positive := 3
    );
    port (
        data_in : in std_logic_vector(DATA_WIDTH - 1 downto 0);
        palette_select : in std_logic_vector(DATA_WIDTH - 1 downto 0);
        data_out : out std_logic_vector(3 * DATA_WIDTH - 1 downto 0)
    );
end entity palette_encoder;

architecture Behavioral of palette_encoder is
    signal palette_ntsc : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_torchlight : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_neon : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_cmyk : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_pastel : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_quadrature : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_earth : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
    signal palette_rhodamine : std_logic_vector(3 * DATA_WIDTH - 1 downto 0);
begin
        palette_muxes : for bit_index in data_out'range generate
            palette_mux : entity work.mux8
                port map (
                    data_in => palette_rhodamine(bit_index) & palette_earth(bit_index) &
                               palette_quadrature(bit_index) & palette_pastel(bit_index) &
                               palette_cmyk(bit_index) & palette_neon(bit_index) &
                               palette_torchlight(bit_index) & palette_ntsc(bit_index),
                    data_out => data_out(bit_index),
                    select_in => palette_select
                );
        end generate;

    process (data_in)
    begin
        case data_in is
            when "000" =>
                palette_ntsc <= "110110110";
                palette_torchlight <= "000000000";
                palette_neon <= "010001100";
                palette_cmyk <= "000000000";
                palette_pastel <= "100101111";
                palette_quadrature <= "010110010";
                palette_earth <= "011010001";
                palette_rhodamine <= "001000010";

            when "001" =>
                palette_ntsc <= "110110000";
                palette_torchlight <= "001000000";
                palette_neon <= "100010110";
                palette_cmyk <= "000101110";
                palette_pastel <= "101100110";
                palette_quadrature <= "001100001";
                palette_earth <= "100011000";
                palette_rhodamine <= "001001100";
            when "010" =>
                palette_ntsc <= "000110110";
                palette_torchlight <= "010000000";
                palette_neon <= "110000101";
                palette_cmyk <= "011110110";
                palette_pastel <= "111100101";
                palette_quadrature <= "011111100";
                palette_earth <= "010110011";
                palette_rhodamine <= "000010110";
            when "011" =>
                palette_ntsc <= "000110000";
                palette_torchlight <= "011000000";
                palette_neon <= "110010001";
                palette_cmyk <= "100001101";
                palette_pastel <= "110011100";
                palette_quadrature <= "100101110";
                palette_earth <= "010110011";
                palette_rhodamine <= "000100011";
            when "100" =>
                palette_ntsc <= "110000110";
                palette_torchlight <= "100100000";
                palette_neon <= "111110000";
                palette_cmyk <= "110011101";
                palette_pastel <= "111111100";
                palette_quadrature <= "000111111";
                palette_earth <= "011011101";
                palette_rhodamine <= "101000100";
            when "101" =>
                palette_ntsc <= "110000000";
                palette_torchlight <= "110100000";
                palette_neon <= "011110010";
                palette_cmyk <= "101110001";
                palette_pastel <= "100111101";
                palette_quadrature <= "101011110";
                palette_earth <= "100010110";
                palette_rhodamine <= "111000110";
            when "110" =>
                palette_ntsc <= "000000110";
                palette_torchlight <= "110110000";
                palette_neon <= "010110011";
                palette_cmyk <= "111110000";
                palette_pastel <= "011110100";
                palette_quadrature <= "111001101";
                palette_earth <= "101001001";
                palette_rhodamine <= "111100001";
            when "111" =>
                palette_ntsc <= "000000000";
                palette_torchlight <= "111111010";
                palette_neon <= "001110111";
                palette_cmyk <= "110110110";
                palette_pastel <= "100110111";
                palette_quadrature <= "100000100";
                palette_earth <= "110011000";
                palette_rhodamine <= "110101101";
            when others =>
                palette_ntsc <= (others => 'X');
                palette_torchlight <= (others => 'X');
                palette_neon <= (others => 'X');
                palette_cmyk <= (others => 'X');
                palette_pastel <= (others => 'X');
                palette_quadrature <= (others => 'X');
                palette_earth <= (others => 'X');
                palette_rhodamine <= (others => 'X');
        end case;
    end process;

end architecture;

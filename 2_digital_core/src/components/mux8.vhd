
--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : mux8.vhd
-- Author       : CA
-- Date         : 2026-11-29
--
-- Description  :
--      8-to-1 multiplexer.
--      Selects one of eight input bits based on a 3-bit selection signal.
--
-- Inputs       :
--      data_in   : 8-bit input vector.
--      select_in : 3-bit selection signal.
--
-- Outputs      :
--      data_out  : Selected output bit.
--
-- Dependencies :
--      IEEE.STD_LOGIC_1164
--      IEEE.NUMERIC_STD (if required)
--
-- Target       : Digilent Zybo Z7 (Zynq-7000)
-- Tool         : Xilinx Vivado
--
-- Revision History:
--      2026-11-29  Initial version
--
--------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.all;

entity mux8 is
    port (
        data_in : in std_logic_vector(7 downto 0);
        data_out : out std_logic;
        select_in : in std_logic_vector(2 downto 0)
    );
end entity;

architecture Behavioral of mux8 is
begin
    process (data_in, select_in)
    begin
        case select_in is
            when "000" =>
                data_out <= data_in(0);
            when "001" =>
                data_out <= data_in(1);
            when "010" =>
                data_out <= data_in(2);
            when "011" =>
                data_out <= data_in(3);
            when "100" =>
                data_out <= data_in(4);
            when "101" =>
                data_out <= data_in(5);
            when "110" =>
                data_out <= data_in(6);
            when "111" =>
                data_out <= data_in(7);
            when others =>
                data_out <= 'X';
        end case;
    end process;
end architecture;
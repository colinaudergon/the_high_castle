--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : alu.vhd
-- Author       : CA
-- Date         : 2026-11-29
--
-- Description  :
--      3 bits alu
--      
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
use IEEE.NUMERIC_STD.all;

entity alu is
    port (
        data_a_in : in std_logic_vector(2 downto 0);
        data_b_in : in std_logic_vector(2 downto 0);
        data_c_in : in std_logic_vector(2 downto 0);

        and_out : out std_logic_vector(2 downto 0);
        nand_out : out std_logic_vector(2 downto 0);
        or_out : out std_logic_vector(2 downto 0);
        nor_out : out std_logic_vector(2 downto 0);
        xor_out : out std_logic_vector(2 downto 0);
        xnor_out : out std_logic_vector(2 downto 0);
        add_out : out std_logic_vector(2 downto 0);
        sub_out : out std_logic_vector(2 downto 0)
    );
end entity;

architecture Behavioral of alu is
    signal adder_internal : unsigned(3 downto 0);
    signal substractor_internal : unsigned(3 downto 0);
begin

    and_out <= data_a_in and data_b_in and data_c_in;
    nand_out <= not (data_a_in and data_b_in and data_c_in);
    or_out <= data_a_in or data_b_in or data_c_in;
    nor_out <= not (data_a_in or data_b_in or data_c_in);
    xor_out <= data_a_in xor data_b_in xor data_c_in;
    xnor_out <= data_a_in xnor data_b_in xnor data_c_in;

    -- Arithmetic operations (3-bit results)
    adder_internal <= ('0' & unsigned(data_a_in)) +
                      ('0' & unsigned(data_b_in)) +
                      ('0' & unsigned(data_c_in));

    substractor_internal <= ('0' & unsigned(data_a_in)) -
                            ('0' & unsigned(data_b_in)) -
                            ('0' & unsigned(data_c_in));

    add_out <= std_logic_vector(adder_internal(2 downto 0));
    sub_out <= std_logic_vector(substractor_internal(2 downto 0));

end architecture;
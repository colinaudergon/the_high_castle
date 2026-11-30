--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : shift_register.vhd
-- Author       : CA
-- Date         : 2026-11-30
--
-- Description  :
--      Shifts a serial input through a configurable delay register.
--
-- Inputs       :
--      clk, reset, data_in
--
-- Outputs      :
--      data_out
--
-- Dependencies :
--      IEEE.STD_LOGIC_1164
--
-- Target       : Digilent Zybo Rev. B (Zynq-7000)
-- Tool         : Xilinx Vivado
--
-- Revision History:
--      2026-11-40  Initial version
--
--------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity shift_register is
    generic (
        DELAY : positive := 8
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        data_in  : in  std_logic;
        data_out : out std_logic_vector(DELAY-1 downto 0)
    );
end entity shift_register;


architecture Behavioral of shift_register is

    signal shift_reg : std_logic_vector(DELAY-1 downto 0)
                       := (others => '0');

begin

    process(clk, reset)
    begin

        if reset = '1' then

            -- Asynchronous reset
            shift_reg <= (others => '0');

        elsif rising_edge(clk) then

            shift_reg(0) <= data_in;

            for i in 1 to DELAY-1 loop
                shift_reg(i) <= shift_reg(i-1);
            end loop;

        end if;

    end process;

    -- Expose every register stage
    data_out <= shift_reg;

end architecture Behavioral;

--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : debounce.vhd
-- Author       : CA
-- Date         : 2026-11-30
--
-- Description  :
--      Debounces a button input using a stability counter.
--
-- Inputs       :
--      clk, reset, button_in
--
-- Outputs      :
--      button_out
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
use IEEE.STD_LOGIC_1164.all;

entity debounce is
    generic (
        STABLE_CYCLES : positive := 2500000
    );
    port (
        clk : in std_logic;
        reset : in std_logic;
        button_in : in std_logic;
        button_out : out std_logic
    );
end entity debounce;

architecture Behavioral of debounce is

    -- Two-stage synchronizer
    signal sync_1 : std_logic := '0';
    signal sync_2 : std_logic := '0';

    -- Debounced state
    signal button_state : std_logic := '0';

    -- Stability counter
    signal counter : natural range 0 to STABLE_CYCLES - 1 := 0;

begin

    process (clk, reset)
    begin
        if reset = '1' then
            -- Asynchronous reset
            button_state <= '0';
        elsif rising_edge(clk) then

            --------------------------------------------------------
            -- Synchronize asynchronous button input
            --------------------------------------------------------

            sync_1 <= button_in;
            sync_2 <= sync_1;

            --------------------------------------------------------
            -- Debounce
            --------------------------------------------------------

            if sync_2 = button_state then

                -- Input matches current state
                counter <= 0;

            else

                -- Input differs: count consecutive stable cycles
                if counter = STABLE_CYCLES - 1 then

                    -- Accept new button state
                    button_state <= sync_2;
                    counter <= 0;

                else

                    counter <= counter + 1;

                end if;

            end if;

        end if;
    end process;

    button_out <= button_state;

end architecture Behavioral;
--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : toggle_signal.vhd
-- Author       : CA
-- Date         : 2026-11-30
--
-- Description  :
--      Toggles an output on each debounced button press.
--
-- Inputs       :
--      clk, reset, button_in
--
-- Outputs      :
--      data_out
--
-- Dependencies :
--      IEEE.STD_LOGIC_1164
--      debounce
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

entity toggle_signal is
    generic (
        STABLE_CYCLES : positive := 2500000
    );
    port (
        clk : in std_logic;
        reset : in std_logic;
        button_in : in std_logic;
        data_out : out std_logic
    );
end entity toggle_signal;

architecture Behavioral of toggle_signal is

    -- Signals
    signal button_clean : std_logic;
    signal button_previous : std_logic := '0';
    signal toggle_state : std_logic := '0';
    signal button_sync_1 : std_logic := '0';
    signal button_sync_2 : std_logic := '0';

    -- Attributes
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of button_sync_1 : signal is "TRUE";
    attribute ASYNC_REG of button_sync_2 : signal is "TRUE";

begin

    --------------------------------------------------------
    -- Button debouncer
    --------------------------------------------------------

    debounce_inst : entity work.debounce
        generic map(
            STABLE_CYCLES => STABLE_CYCLES
        )
        port map(
            clk => clk,
            reset => reset,
            button_in => button_sync_2,
            button_out => button_clean
        );

    --------------------------------------------------------
    -- Toggle logic
    --------------------------------------------------------

    process (clk, reset)
    begin
        if reset = '1' then
            button_sync_1 <= '0';
            button_sync_2 <= '0';

        elsif rising_edge(clk) then
            button_sync_1 <= button_in;
            button_sync_2 <= button_sync_1;
        end if;
    end process;

    process (clk, reset)
    begin

        if reset = '1' then

            button_previous <= '0';
            toggle_state <= '0';

        elsif rising_edge(clk) then

            button_previous <= button_clean;

            -- Detect rising edge
            if button_clean = '1' and button_previous = '0' then
                toggle_state <= not toggle_state;
            end if;

        end if;

    end process;

    --------------------------------------------------------
    -- Output
    --------------------------------------------------------

    data_out <= toggle_state;

end architecture Behavioral;
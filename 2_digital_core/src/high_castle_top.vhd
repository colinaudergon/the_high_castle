--------------------------------------------------------------------------------
-- Project      : FPGA Project
-- File         : high_castle_top.vhd
-- Author       : CA
-- Date         : 2026-11-30
--
-- Description  :
--      Top-level button controls and ALU operation selection.
--
-- Inputs       :
--      clk, reset, btn, select_in
--
-- Outputs      :
--      led, data_out
--
-- Dependencies :
--      IEEE.STD_LOGIC_1164
--      alu, toggle_signal, mux8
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

entity high_castle_top is
    generic (

        DEBOUNCE_CLOCK_CYCLES : positive := 625000;

        BUTTON_COUNT : positive := 9;
        DATA_BUS_WIDTH : positive := 3;
        NUMBER_OF_OPERATIONS : positive := 8
    );
    port (
        clk : in std_logic;
        reset : in std_logic;
        btn : in std_logic_vector(BUTTON_COUNT - 1 downto 0);
        led : out std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);

        select_in : in std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
        data_out : out std_logic_vector(DATA_BUS_WIDTH - 1 downto 0)

    );
end entity high_castle_top;

architecture Behavioral of high_castle_top is

    signal toggle_outputs : std_logic_vector(BUTTON_COUNT - 1 downto 0);
    signal reset_signal : std_logic := '0';

    signal data_a_in : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal data_b_in : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal data_c_in : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);

    signal result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);

    -- ALU operation outputs
    signal and_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal nand_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal or_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal nor_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal xor_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal xnor_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal add_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);
    signal sub_result : std_logic_vector(DATA_BUS_WIDTH - 1 downto 0);

    -- Multiplexer input vectors
    signal mux_data_0 : std_logic_vector(NUMBER_OF_OPERATIONS - 1 downto 0);
    signal mux_data_1 : std_logic_vector(NUMBER_OF_OPERATIONS - 1 downto 0);
    signal mux_data_2 : std_logic_vector(NUMBER_OF_OPERATIONS - 1 downto 0);

begin

    --------------------------------------------------------------------
    --     -- ALU INSTANCE
    --     --------------------------------------------------------------------

    ALU1 : entity work.alu
        port map(
            data_a_in => data_a_in,
            data_b_in => data_b_in,
            data_c_in => data_c_in,

            and_out => and_result,
            nand_out => nand_result,
            or_out => or_result,
            nor_out => nor_result,
            xor_out => xor_result,
            xnor_out => xnor_result,
            add_out => add_result,
            sub_out => sub_result
        );

    --------------------------------------------------------
    -- Toggle signal instances
    --------------------------------------------------------

    toggle_gen : for i in 0 to BUTTON_COUNT - 1 generate

        toggle_inst : entity work.toggle_signal
            generic map(
                STABLE_CYCLES => DEBOUNCE_CLOCK_CYCLES
            )
            port map(
                clk => clk,
                reset => reset_signal,
                button_in => btn(i),
                data_out => toggle_outputs(i)
            );

    end generate;

    --------------------------------------------------------------------
    -- MULTIPLEXER INPUT MAPPING
    --------------------------------------------------------------------

    -- Bit 0 of each ALU operation
    mux_data_0 <= (
        7 => sub_result(0),
        6 => add_result(0),
        5 => xnor_result(0),
        4 => xor_result(0),
        3 => nor_result(0),
        2 => or_result(0),
        1 => nand_result(0),
        0 => and_result(0)
        );

    -- Bit 1 of each ALU operation
    mux_data_1 <= (
        7 => sub_result(1),
        6 => add_result(1),
        5 => xnor_result(1),
        4 => xor_result(1),
        3 => nor_result(1),
        2 => or_result(1),
        1 => nand_result(1),
        0 => and_result(1)
        );

    -- Bit 2 of each ALU operation
    mux_data_2 <= (
        7 => sub_result(2),
        6 => add_result(2),
        5 => xnor_result(2),
        4 => xor_result(2),
        3 => nor_result(2),
        2 => or_result(2),
        1 => nand_result(2),
        0 => and_result(2)
        );

    ------------------------------------------------------------------
    -- 8:1 MULTIPLEXERS
    -------------------------------------------------------------------

    MUX0 : entity work.mux8
        port map(
            data_in => mux_data_0,
            select_in => select_in,
            data_out => result(0)
        );

    MUX1 : entity work.mux8
        port map(
            data_in => mux_data_1,
            select_in => select_in,
            data_out => result(1)
        );

    MUX2 : entity work.mux8
        port map(
            data_in => mux_data_2,
            select_in => select_in,
            data_out => result(2)
        );

    -- reset
    reset_signal <= reset;

    -- inputs

    data_a_in(0) <= toggle_outputs(0);
    data_a_in(1) <= toggle_outputs(1);
    data_a_in(2) <= toggle_outputs(2);

    data_b_in(0) <= toggle_outputs(3);
    data_b_in(1) <= toggle_outputs(4);
    data_b_in(2) <= toggle_outputs(5);

    data_c_in(0) <= toggle_outputs(6);
    data_c_in(1) <= toggle_outputs(7);
    data_c_in(2) <= toggle_outputs(8);

    -- outputs

    -- selected operation
    led(0) <= select_in(0);
    led(1) <= select_in(1);
    led(2) <= select_in(2);

    data_out(0) <= result(0);
    data_out(1) <= result(1);
    data_out(2) <= result(2);

end architecture Behavioral;
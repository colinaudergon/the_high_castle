-- library IEEE;
-- use IEEE.STD_LOGIC_1164.ALL;

-- entity high_castle_top is
--     port (
--         -- Data inputs
--         data_a_in : in std_logic_vector(2 downto 0);
--         data_b_in : in std_logic_vector(2 downto 0);
--         data_c_in : in std_logic_vector(2 downto 0);

--         -- ALU operation selection
--         select_in : in std_logic_vector(2 downto 0);

--         -- LED outputs
--         led : out std_logic_vector(2 downto 0)
--     );
-- end entity high_castle_top;

-- architecture Behavioral of high_castle_top is

--     -- ALU operation outputs
--     signal and_result  : std_logic_vector(2 downto 0);
--     signal nand_result : std_logic_vector(2 downto 0);
--     signal or_result   : std_logic_vector(2 downto 0);
--     signal nor_result  : std_logic_vector(2 downto 0);
--     signal xor_result  : std_logic_vector(2 downto 0);
--     signal xnor_result : std_logic_vector(2 downto 0);
--     signal add_result  : std_logic_vector(2 downto 0);
--     signal sub_result  : std_logic_vector(2 downto 0);

--     -- Multiplexer input vectors
--     signal mux_data_0 : std_logic_vector(7 downto 0);
--     signal mux_data_1 : std_logic_vector(7 downto 0);
--     signal mux_data_2 : std_logic_vector(7 downto 0);

-- begin

--     --------------------------------------------------------------------
--     -- ALU INSTANCE
--     --------------------------------------------------------------------

--     ALU1 : entity work.alu
--         port map (
--             data_a_in => data_a_in,
--             data_b_in => data_b_in,
--             data_c_in => data_c_in,

--             and_out   => and_result,
--             nand_out  => nand_result,
--             or_out    => or_result,
--             nor_out   => nor_result,
--             xor_out   => xor_result,
--             xnor_out  => xnor_result,
--             add_out   => add_result,
--             sub_out   => sub_result
--         );

--     --------------------------------------------------------------------
--     -- MULTIPLEXER INPUT MAPPING
--     --------------------------------------------------------------------

--     -- Bit 0 of each ALU operation
--     mux_data_0 <= (
--         7 => sub_result(0),
--         6 => add_result(0),
--         5 => xnor_result(0),
--         4 => xor_result(0),
--         3 => nor_result(0),
--         2 => or_result(0),
--         1 => nand_result(0),
--         0 => and_result(0)
--     );

--     -- Bit 1 of each ALU operation
--     mux_data_1 <= (
--         7 => sub_result(1),
--         6 => add_result(1),
--         5 => xnor_result(1),
--         4 => xor_result(1),
--         3 => nor_result(1),
--         2 => or_result(1),
--         1 => nand_result(1),
--         0 => and_result(1)
--     );

--     -- Bit 2 of each ALU operation
--     mux_data_2 <= (
--         7 => sub_result(2),
--         6 => add_result(2),
--         5 => xnor_result(2),
--         4 => xor_result(2),
--         3 => nor_result(2),
--         2 => or_result(2),
--         1 => nand_result(2),
--         0 => and_result(2)
--     );

--     --------------------------------------------------------------------
--     -- 8:1 MULTIPLEXERS
--     --------------------------------------------------------------------

--     MUX0 : entity work.mux8
--         port map (
--             data_in   => mux_data_0,
--             select_in => select_in,
--             data_out  => led(0)
--         );

--     MUX1 : entity work.mux8
--         port map (
--             data_in   => mux_data_1,
--             select_in => select_in,
--             data_out  => led(1)
--         );

--     MUX2 : entity work.mux8
--         port map (
--             data_in   => mux_data_2,
--             select_in => select_in,
--             data_out  => led(2)
--         );

-- end architecture Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity high_castle_top is
    port (
        clk : in std_logic;
        led : out std_logic_vector(2 downto 0)
    );
end entity high_castle_top;


architecture Behavioral of high_castle_top is

    signal counter : integer range 0 to 62500000 := 0;
    signal led_state : std_logic := '0';

begin

    process(clk)
    begin
        if rising_edge(clk) then

            if counter = 62500000 then
                counter <= 0;
                led_state <= not led_state;
            else
                counter <= counter + 1;
            end if;

        end if;
    end process;

    led(0) <= led_state;
    led(1) <= '0';
    led(2) <= '0';

end architecture Behavioral;
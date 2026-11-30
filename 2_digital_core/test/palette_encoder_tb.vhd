library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;

entity palette_encoder_tb is
end entity;

architecture test of palette_encoder_tb is
    type palette_values is array (0 to 7) of std_logic_vector(8 downto 0);
    constant values_for_zero : palette_values := (
        "110110110", "000000000", "010001100", "000000000",
        "100101111", "010110010", "011010001", "001000010"
    );
    constant values_for_seven : palette_values := (
        "000000000", "111111010", "001110111", "110110110",
        "100110111", "100000100", "110011000", "110101101"
    );
    signal data_in : std_logic_vector(2 downto 0) := "000";
    signal palette_select : std_logic_vector(2 downto 0) := "000";
    signal data_out : std_logic_vector(8 downto 0);
begin
    dut : entity work.palette_encoder
        port map (
            data_in => data_in,
            palette_select => palette_select,
            data_out => data_out
        );

    test_palettes : process
    begin
        for selection in 0 to 7 loop
            palette_select <= std_logic_vector(to_unsigned(selection, palette_select'length));
            data_in <= "000";
            wait for 1 ns;
            assert data_out = values_for_zero(selection)
                report "Incorrect palette for input 000 and selection " & integer'image(selection)
                severity failure;

            data_in <= "111";
            wait for 1 ns;
            assert data_out = values_for_seven(selection)
                report "Incorrect palette for input 111 and selection " & integer'image(selection)
                severity failure;
        end loop;

        palette_select <= "0X0";
        wait for 1 ns;
        assert data_out = "XXXXXXXXX" severity failure;

        palette_select <= "000";
        data_in <= "0X0";
        wait for 1 ns;
        assert data_out = "XXXXXXXXX" severity failure;

        report "Palette encoder tests passed" severity note;
        wait;
    end process;
end architecture;
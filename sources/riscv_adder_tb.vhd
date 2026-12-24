library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_adder_tb is
end entity riscv_adder_tb;

architecture sim of riscv_adder_tb is

    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal i_a, i_b       : std_logic_vector(31 downto 0);

    signal i_sign, i_sub  : std_logic;

    signal o_sum          : std_logic_vector(32 downto 0);
   
begin
    
    uut: entity work.riscv_adder
        generic map (
            N => 32)
        port map (
            i_a    => i_a,
            i_b    => i_b,
            i_sign => i_sign,
            i_sub  => i_sub,
            o_sum  => o_sum);

    stim_p: process

        begin
            -- Test case 1: Addition of two positive numbers
            i_a <= x"00000005"; -- 5
            i_b <= x"00000003"; -- 3
            i_sign <= '0';      -- Unsigned
            i_sub <= '0';       -- Addition
            wait for CLK_PERIOD;

            -- Test case 2: Subtraction of two positive numbers
            i_a <= x"00000005"; -- 5
            i_b <= x"00000003"; -- 3
            i_sign <= '0';      -- Unsigned
            i_sub <= '1';       -- Subtraction
            wait for CLK_PERIOD;

            -- Test case 3: Addition of a positive and a negative number (signed)
            i_a <= x"00000005"; -- 5
            i_b <= x"FFFFFFFD"; -- -3 (two's complement)
            i_sign <= '1';      -- Signed
            i_sub <= '0';       -- Addition
            wait for CLK_PERIOD;

            -- Test case 4: Subtraction of a positive and a negative number (signed)
            i_a <= x"00000005"; -- 5
            i_b <= x"FFFFFFFD"; -- -3 (two's complement)
            i_sign <= '1';      -- Signed
            i_sub <= '1';       -- Subtraction
            wait for CLK_PERIOD;

            i_a <= x"00000000"; -- 5
            i_b <= x"00000000"; -- -3 (two's complement)
            i_sign <= '0';      -- Signed
            i_sub <= '0';       -- Subtraction
            wait for CLK_PERIOD;

            assert false report "Simulation complete!" severity failure;
            wait; -- Suspends the process forever

        end process;
    end sim;


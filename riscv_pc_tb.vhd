library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_pc_tb is
end entity riscv_pc_tb;

architecture sim of riscv_pc_tb is
    
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal i_stall, i_transfert,  i_rstn    : std_logic;
    signal i_clk                            : std_logic:= '0';
    signal target                           : std_logic_vector(XLEN-1 downto 0);
    signal o_pc                             : std_logic_vector(XLEN-1 downto 0);

begin

    uut: entity work.riscv_pc
        generic map (
            RESET_VECTOR => 16#00000000#)
        port map (
            i_clk       => i_clk,
            i_rstn      => i_rstn,
            i_stall     => i_stall,
            i_transfert => i_transfert,
            i_target    => target,
            o_pc        => o_pc);


    i_clk <= not i_clk after CLK_PERIOD / 2;



    stim_p: process

     
        begin
            -- Test case 1: Reset the PC
            i_rstn <= '0';
            wait for CLK_PERIOD;
            i_rstn <= '1';
            wait for CLK_PERIOD;

            -- Test case 2: Normal increment of PC
            i_stall <= '0';
            i_transfert <= '0';
            wait for CLK_PERIOD;

            -- Test case 3: Stall the PC
            i_stall <= '1';
            wait for CLK_PERIOD;

            -- Test case 4: Transfer to a new target address
            i_stall <= '0';
            i_transfert <= '1';
            target <= x"00000010"; -- New target address
            wait for CLK_PERIOD;

            i_rstn <= '1';
            wait for CLK_PERIOD;

            assert false report "Simulation complete!" severity failure;
            wait; -- Suspends the process forever
            
        end process;
    end sim;


            
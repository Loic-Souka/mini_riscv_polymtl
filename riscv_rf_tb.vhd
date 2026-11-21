library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_rf_tb is
end entity riscv_rf_tb;

architecture sim of riscv_rf_tb is
    
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal i_clk     : std_logic := '0';
    signal i_rstn    : std_logic := '0';
    signal i_we      : std_logic := '0';
    signal i_addr_ra : std_logic_vector(REG_WIDTH-1 downto 0) := (others => '0');
    signal o_data_ra : std_logic_vector(XLEN-1 downto 0);
    signal i_addr_rb : std_logic_vector(REG_WIDTH-1 downto 0) := (others => '0');
    signal o_data_rb : std_logic_vector(XLEN-1 downto 0);
    signal i_addr_w  : std_logic_vector(REG_WIDTH-1 downto 0) := (others => '0');
    signal i_data_w  : std_logic_vector(XLEN-1 downto 0) := (others => '0');

begin

    
    uut: entity work.riscv_rf
        port map (
            i_clk     => i_clk,
            i_rstn    => i_rstn,
            i_we      => i_we,
            i_addr_ra => i_addr_ra,
            o_data_ra => o_data_ra,
            i_addr_rb => i_addr_rb,
            o_data_rb => o_data_rb,
            i_addr_w  => i_addr_w,
            i_data_w  => i_data_w);

    i_clk <= not i_clk after CLK_PERIOD / 2;


    
     stim_p: process

        begin

            -- Test case 1: Reset the register file
            i_rstn <= '0';
            wait for CLK_PERIOD;
            i_rstn <= '1';
            wait for CLK_PERIOD;

            -- Test case 2: Write to a register and read it back
            i_we <= '1';
            i_addr_w <= b"00001"; -- Write to register x1
            i_data_w <= x"0000000A"; -- Write value 10
            wait for CLK_PERIOD;

            i_we <= '0'; -- Disable write
            i_addr_ra <= b"00001"; -- Read from register x1
            wait for CLK_PERIOD;

            i_we <= '1';
            i_addr_w <= b"00010"; -- Write to register x2
            i_data_w <= x"0000001A"; -- Write value 26
            wait for CLK_PERIOD;

            i_we <= '0';
            i_addr_ra <= b"00001"; -- Read from register x1
            i_addr_rb <= b"00010"; -- Read from register x2
            wait for CLK_PERIOD;

            i_rstn <= '1';
            wait for CLK_PERIOD;

            i_rstn <= '0';
            wait for CLK_PERIOD;

            assert false report "Simulation complete!" severity failure;
            wait; -- Suspends the process forever

        end process;

    end sim;

          

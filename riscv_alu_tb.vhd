library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_alu_tb is
end entity riscv_alu_tb;

architecture sim of riscv_alu_tb is

    constant CLK_PERIOD : time := 50 ns; -- 50 MHz

    signal i_arith  :   std_logic;                                -- Arith/Logic
    signal i_sign   :   std_logic;                                -- Signed/Unsigned
    signal i_opcode :   std_logic_vector(ALUOP_WIDTH-1 downto 0); -- ALU opcodes
    signal i_shamt  :   std_logic_vector(SHAMT_WIDTH-1 downto 0); -- Shift Amount
    signal i_src1   :   std_logic_vector(XLEN-1 downto 0);        -- Operand A
    signal i_src2   :   std_logic_vector(XLEN-1 downto 0);        -- Operand B
    signal  o_res   :  std_logic_vector(XLEN-1 downto 0);     
   
begin
    
    uut: entity work.riscv_alu
        port map (
            i_arith    => i_arith,
            i_sign    => i_sign,
            i_opcode => i_opcode,
            i_shamt => i_shamt,
            i_src1 => i_src1,
            i_src2 => i_src2,
            o_res => o_res);

    stim_p: process
            
        begin

            i_src1 <= std_logic_vector(to_unsigned(15, XLEN));
            i_src2 <= std_logic_vector(to_unsigned(7, XLEN));
            i_shamt <= std_logic_vector(to_unsigned(2, SHAMT_WIDTH));

            -------------------------------------------------------------------
    -- 1. ARITHMETIC OPERATIONS
    -------------------------------------------------------------------
    -- Addition: ALUOP_ADD and i_arith = 0[cite: 14]
    -- Expected output: 15 + 7 = 22
    i_opcode <= ALUOP_ADD;
    i_arith  <= '0';
    i_sign   <= '0'; 
    wait for CLK_PERIOD;

    -- Subtraction: ALUOP_ADD and i_arith = 1[cite: 14]
    -- Expected output: 15 - 7 = 8
    i_opcode <= ALUOP_ADD;
    i_arith  <= '1';
    wait for CLK_PERIOD;

    -------------------------------------------------------------------
    -- 2. LOGICAL OPERATIONS
    -------------------------------------------------------------------
    -- AND: ALUOP_AND[cite: 14]
    -- Expected output: "1111" AND "0111" = "0111" (7)
    i_opcode <= ALUOP_AND;
    wait for CLK_PERIOD;

    -- OR: ALUOP_OR[cite: 14]
    -- Expected output: "1111" OR "0111" = "1111" (15)
    i_opcode <= ALUOP_OR;
    wait for CLK_PERIOD;

    -- XOR: ALUOP_XOR[cite: 14]
    -- Expected output: "1111" XOR "0011" = "1000" (8)
    i_opcode <= ALUOP_XOR;
    wait for CLK_PERIOD;

    -------------------------------------------------------------------
    -- 3. SHIFT OPERATIONS
    -------------------------------------------------------------------
    -- Shift Left Logical (SLL): ALUOP_SL and i_arith = 0[cite: 14]
    -- Expected output: 15 shifted left by 2 = 60
    i_opcode <= ALUOP_SL;
    i_arith  <= '0';
    wait for CLK_PERIOD;

    -- Shift Right Logical (SRL): ALUOP_SR and i_arith = 0[cite: 14]
    -- Expected output: 15 shifted right by 2 (zero filled) = 3
    i_opcode <= ALUOP_SR;
    i_arith  <= '0';
    wait for CLK_PERIOD;

    -- Shift Right Arithmetic (SRA): ALUOP_SR and i_arith = 1[cite: 14]
    -- Change src1 to a negative number to test MSB replication
    i_src1   <= std_logic_vector(to_signed(-16, XLEN)); 
    i_opcode <= ALUOP_SR;
    i_arith  <= '1';
    wait for CLK_PERIOD;

    -------------------------------------------------------------------
    -- 4. COMPARISON OPERATIONS (Set Less Than)
    -------------------------------------------------------------------
    -- Set Less Than Signed (SLT)
    -- Testing: -16 < 3. Expected output: 1 (True)
    i_src1   <= std_logic_vector(to_signed(-16, XLEN));
    i_src2   <= std_logic_vector(to_signed(3, XLEN));
    i_opcode <= ALUOP_SLT;
    i_sign   <= '1'; -- Enables sign-extension in the adder
    wait for CLK_PERIOD;

    -- Set Less Than Unsigned (SLTU)
    -- The bit pattern for -16 is a massive positive number when unsigned.
    -- Testing: 4294967280 < 3. Expected output: 0 (False)
    i_opcode <= ALUOP_SLT;
    i_sign   <= '0'; -- Forces zero-padding in the adder
    wait for CLK_PERIOD;


    i_sign <= '0';
    wait for CLK_PERIOD;

    -- End simulation
    assert false report "Simulation complete!" severity failure;
    wait; -- Suspends the process forever


        end process;
    end sim;





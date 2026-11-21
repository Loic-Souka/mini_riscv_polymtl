library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_decoder is
    port(
        i_funct3  : in  std_logic_vector(2 downto 0);
        i_funct7  : in  std_logic_vector(6 downto 0);
        i_opcode  : in  std_logic_vector(6 downto 0);
        o_branch  : out std_logic;
        o_jump    : out std_logic;
        o_rw      : out std_logic;
        o_wb      : out std_logic;
        o_src_imm : out std_logic;
        o_sign    : out std_logic;
        o_arith   : out std_logic;
        o_alu_op  : out std_logic_vector(ALUOP_WIDTH-1 downto 0) -- Fixed vector size
    );
end entity riscv_decoder;

architecture beh of riscv_decoder is
begin

    process(i_funct3, i_funct7, i_opcode) 
    begin
        -- Default values
        o_branch  <= '0';
        o_jump    <= '0';
        o_rw      <= '0';
        o_wb      <= '0';
        o_src_imm <= '0';
        o_sign    <= '0';
        o_arith   <= '0';
        o_alu_op  <= (others => '0');

        case i_opcode is
            -- BRANCH (BEQ)[cite: 5, 6]
            when "1100011" => 
                o_branch <= '1';
                o_sign   <= '1';
                o_arith  <= '1';
                o_alu_op <= ALUOP_ADD;

            -- JAL[cite: 5, 6]
            when "1101111" => 
                o_jump    <= '1';
                o_wb      <= '1';
                o_src_imm <= '1';
                o_alu_op  <= ALUOP_ADD;

            -- JALR[cite: 5, 6]
            when "1100111" => 
                o_jump    <= '1';
                o_wb      <= '1';
                o_src_imm <= '1';
                o_alu_op  <= ALUOP_ADD;

            -- LW[cite: 5, 6]
            when "0000011" => 
                o_rw      <= '1'; 
                o_wb      <= '1'; 
                o_src_imm <= '1'; 
                o_sign    <= '1';
                o_alu_op  <= ALUOP_ADD;

            -- SW[cite: 5, 6]
            when "0100011" => 
                o_rw      <= '1'; 
                o_src_imm <= '1'; 
                o_sign    <= '1';
                o_alu_op  <= ALUOP_ADD;

            -- LUI[cite: 5, 7]
            when "0110111" => 
                o_wb      <= '1';
                o_src_imm <= '1';
                o_alu_op  <= ALUOP_ADD;

            -- OP-IMM[cite: 5, 7, 8]
            when "0010011" => 
                o_wb      <= '1';
                o_src_imm <= '1';
                case i_funct3 is
                    when "000" => -- ADDI[cite: 5, 7]
                        o_sign   <= '1';
                        o_alu_op <= ALUOP_ADD;
                    when "010" => -- SLTI[cite: 5, 7]
                        o_sign   <= '1';
                        o_alu_op <= ALUOP_SLT;
                    when "011" => -- SLTIU[cite: 5, 7]
                        o_sign   <= '0';
                        o_alu_op <= ALUOP_SLT;
                    when "100" => -- XORI[cite: 5, 7]
                        o_alu_op <= ALUOP_XOR;
                    when "110" => -- ORI[cite: 5, 7]
                        o_alu_op <= ALUOP_OR;
                    when "111" => -- ANDI[cite: 5, 7]
                        o_alu_op <= ALUOP_AND;
                    when "001" => -- SLLI[cite: 5, 8]
                        o_alu_op <= ALUOP_SL;
                    when "101" => -- SRLI / SRAI[cite: 5, 8]
                        o_arith  <= i_funct7(5); 
                        o_alu_op <= ALUOP_SR;
                    when others =>
                        null;
                end case;

            -- OP (Register-Register)[cite: 5, 8]
            when "0110011" => 
                o_wb <= '1';
                case i_funct3 is
                    when "000" => -- ADD / SUB[cite: 5, 8]
                        o_arith  <= i_funct7(5);
                        o_sign   <= '1';
                        o_alu_op <= ALUOP_ADD;
                    when "001" => -- SLL[cite: 5, 8]
                        o_alu_op <= ALUOP_SL;
                    when "010" => -- SLT[cite: 5, 8]
                        o_sign   <= '1';
                        o_alu_op <= ALUOP_SLT;
                    when "011" => -- SLTU[cite: 5, 8]
                        o_sign   <= '0';
                        o_alu_op <= ALUOP_SLT;
                    when "100" => -- XOR[cite: 5, 8]
                        o_alu_op <= ALUOP_XOR;
                    when "101" => -- SRL / SRA[cite: 5, 8]
                        o_arith  <= i_funct7(5); 
                        o_alu_op <= ALUOP_SR;
                    when "110" => -- OR[cite: 5, 8]
                        o_alu_op <= ALUOP_OR;
                    when "111" => -- AND[cite: 5, 8]
                        o_alu_op <= ALUOP_AND;
                    when others =>
                        null;
                end case;

            when others =>
                null;
        end case;
    end process;

end architecture beh;
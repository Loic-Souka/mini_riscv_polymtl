library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all; 

entity riscv_eswp is 
    port (
        i_rs1_data : in  std_logic_vector(31 downto 0);
        i_imm      : in  std_logic_vector(31 downto 0);
        i_funct3   : in  std_logic_vector(2 downto 0);
        o_res      : out std_logic_vector(31 downto 0)
    );
end entity riscv_eswp;

architecture beh of riscv_eswp is
    signal w_operand : std_logic_vector(31 downto 0);
begin
    
    -- Sélection de l'opérande selon le signe de funct3 (bit 2)
    -- Si funct3(2) = '0' (positif), on utilise le registre rs1
    -- Si funct3(2) = '1' (négatif), on utilise la valeur immédiate I-IMM
    w_operand <= i_rs1_data when i_funct3(2) = '0' else i_imm;

    -- Opération Endian Swap (inversion de l'ordre des octets)
    -- Que funct3 soit pair ou impair, le renversement des octets 
    -- accomplit la conversion demandée[cite: 25].
    o_res <= w_operand(7 downto 0)   &  -- Octet 0 devient Octet 3
             w_operand(15 downto 8)  &  -- Octet 1 devient Octet 2
             w_operand(23 downto 16) &  -- Octet 2 devient Octet 1
             w_operand(31 downto 24);   -- Octet 3 devient Octet 0

end architecture beh;
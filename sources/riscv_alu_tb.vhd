library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_alu_tb is
end entity riscv_alu_tb;

architecture sim of riscv_alu_tb is

    constant CLK_PERIOD : time := 50 ns; -- délai entre deux stimuli (ALU combinatoire)

    signal i_arith  : std_logic;                                -- Arith/Logic
    signal i_sign   : std_logic;                                -- Signed/Unsigned
    signal i_opcode : std_logic_vector(ALUOP_WIDTH-1 downto 0); -- ALU opcodes
    signal i_shamt  : std_logic_vector(SHAMT_WIDTH-1 downto 0); -- Shift Amount
    signal i_src1   : std_logic_vector(XLEN-1 downto 0);        -- Operand A
    signal i_src2   : std_logic_vector(XLEN-1 downto 0);        -- Operand B
    signal o_res    : std_logic_vector(XLEN-1 downto 0);

begin

    uut: entity work.riscv_alu
        port map (
            i_arith  => i_arith,
            i_sign   => i_sign,
            i_opcode => i_opcode,
            i_shamt  => i_shamt,
            i_src1   => i_src1,
            i_src2   => i_src2,
            o_res    => o_res);

    stim_p: process

        variable nb_erreurs : natural := 0;
        variable n          : natural;

        -- Applique un vecteur de test, attend, puis vérifie la sortie
        procedure check(
            constant nom     : in string;
            constant op      : in std_logic_vector(ALUOP_WIDTH-1 downto 0);
            constant arith   : in std_logic;
            constant sgn     : in std_logic;
            constant a       : in std_logic_vector(XLEN-1 downto 0);
            constant b       : in std_logic_vector(XLEN-1 downto 0);
            constant shamt   : in natural;
            constant attendu : in std_logic_vector(XLEN-1 downto 0)) is
        begin
            i_opcode <= op;
            i_arith  <= arith;
            i_sign   <= sgn;
            i_src1   <= a;
            i_src2   <= b;
            i_shamt  <= std_logic_vector(to_unsigned(shamt, SHAMT_WIDTH));
            wait for CLK_PERIOD;

            if o_res /= attendu then
                nb_erreurs := nb_erreurs + 1;
                report "ECHEC : " & nom & " | obtenu=0x" & to_hstring(o_res) & " attendu=0x" & to_hstring(attendu) severity error;
            else
                report "PASS  : " & nom & " | o_res=0x" & to_hstring(o_res) severity note;
            end if;
        end procedure;

    begin

        -----------------------------------------------------------------------
        -- 1. ADD / SUB
        -----------------------------------------------------------------------
        check("ADD 15+7",          ALUOP_ADD, '0', '0', x"0000000F", x"00000007", 0, x"00000016");
        check("SUB 15-7",          ALUOP_ADD, '1', '0', x"0000000F", x"00000007", 0, x"00000008");
        check("ADD retenue",       ALUOP_ADD, '0', '0', x"FFFFFFFF", x"00000001", 0, x"00000000");
        check("ADD debord. pos.",  ALUOP_ADD, '0', '1', x"7FFFFFFF", x"00000001", 0, x"80000000");
        check("ADD debord. neg.",  ALUOP_ADD, '0', '1', x"80000000", x"80000000", 0, x"00000000");
        check("SUB emprunt",       ALUOP_ADD, '1', '0', x"00000000", x"00000001", 0, x"FFFFFFFF");
        check("SUB debordement",   ALUOP_ADD, '1', '1', x"80000000", x"00000001", 0, x"7FFFFFFF");
        check("SUB neg. du min",   ALUOP_ADD, '1', '1', x"00000000", x"80000000", 0, x"80000000");

        -----------------------------------------------------------------------
        -- 2. SLT / SLTU (i_arith = 1 pour forcer la soustraction)
        -----------------------------------------------------------------------
        check("SLT  -16 < 3",      ALUOP_SLT, '1', '1', x"FFFFFFF0", x"00000003", 0, x"00000001");
        check("SLTU -16 < 3",      ALUOP_SLT, '1', '0', x"FFFFFFF0", x"00000003", 0, x"00000000");
        check("SLT  -1 < 0",       ALUOP_SLT, '1', '1', x"FFFFFFFF", x"00000000", 0, x"00000001");
        check("SLTU max < 0",      ALUOP_SLT, '1', '0', x"FFFFFFFF", x"00000000", 0, x"00000000");
        check("SLT  0 < -1",       ALUOP_SLT, '1', '1', x"00000000", x"FFFFFFFF", 0, x"00000000");
        check("SLTU 0 < max",      ALUOP_SLT, '1', '0', x"00000000", x"FFFFFFFF", 0, x"00000001");
        check("SLT  min < max",    ALUOP_SLT, '1', '1', x"80000000", x"7FFFFFFF", 0, x"00000001");
        check("SLTU 8000 < 7FFF",  ALUOP_SLT, '1', '0', x"80000000", x"7FFFFFFF", 0, x"00000000");
        check("SLT  max < min",    ALUOP_SLT, '1', '1', x"7FFFFFFF", x"80000000", 0, x"00000000");
        check("SLTU 7FFF < 8000",  ALUOP_SLT, '1', '0', x"7FFFFFFF", x"80000000", 0, x"00000001");
        check("SLT  egalite",      ALUOP_SLT, '1', '1', x"12345678", x"12345678", 0, x"00000000");
        check("SLTU egalite",      ALUOP_SLT, '1', '0', x"12345678", x"12345678", 0, x"00000000");

        -----------------------------------------------------------------------
        -- 3. DECALAGES
        -----------------------------------------------------------------------
        check("SLL 15 par 2",      ALUOP_SL, '0', '0', x"0000000F", x"00000000",  2, x"0000003C");
        check("SRL 15 par 2",      ALUOP_SR, '0', '0', x"0000000F", x"00000000",  2, x"00000003");
        check("SRA -16 par 2",     ALUOP_SR, '1', '0', x"FFFFFFF0", x"00000000",  2, x"FFFFFFFC");
        check("SLL par 31",        ALUOP_SL, '0', '0', x"00000001", x"00000000", 31, x"80000000");
        check("SRL par 31",        ALUOP_SR, '0', '0', x"80000000", x"00000000", 31, x"00000001");
        check("SRA neg. par 31",   ALUOP_SR, '1', '0', x"80000000", x"00000000", 31, x"FFFFFFFF");
        check("SRA pos. par 31",   ALUOP_SR, '1', '0', x"7FFFFFFF", x"00000000", 31, x"00000000");
        check("SLL par 0",         ALUOP_SL, '0', '0', x"DEADBEEF", x"00000000",  0, x"DEADBEEF");
        check("SRL par 0",         ALUOP_SR, '0', '0', x"DEADBEEF", x"00000000",  0, x"DEADBEEF");
        check("SRA par 0",         ALUOP_SR, '1', '0', x"DEADBEEF", x"00000000",  0, x"DEADBEEF");
        check("SL avec arith=1",   ALUOP_SL, '1', '0', x"80000001", x"00000000",  1, x"00000002");

        -- Chaque etage du decaleur : 1, 2, 4, 8, 16
        for k in 0 to 4 loop
            n := 2**k;
            check("SLL etage " & integer'image(n), ALUOP_SL, '0', '0', x"00000001", x"00000000", n,
                  std_logic_vector(shift_left(to_unsigned(1, XLEN), n)));
            check("SRL etage " & integer'image(n), ALUOP_SR, '0', '0', x"80000000", x"00000000", n,
                  std_logic_vector(shift_right(unsigned'(x"80000000"), n)));
            check("SRA etage " & integer'image(n), ALUOP_SR, '1', '0', x"80000000", x"00000000", n,
                  std_logic_vector(shift_right(signed'(x"80000000"), n)));
        end loop;

        -----------------------------------------------------------------------
        -- 4. LOGIQUE
        -----------------------------------------------------------------------
        check("AND 15,7",          ALUOP_AND, '0', '0', x"0000000F", x"00000007", 0, x"00000007");
        check("OR  15,7",          ALUOP_OR,  '0', '0', x"0000000F", x"00000007", 0, x"0000000F");
        check("XOR 15,7",          ALUOP_XOR, '0', '0', x"0000000F", x"00000007", 0, x"00000008");
        check("AND AAAA,5555",     ALUOP_AND, '0', '0', x"AAAAAAAA", x"55555555", 0, x"00000000");
        check("OR  AAAA,5555",     ALUOP_OR,  '0', '0', x"AAAAAAAA", x"55555555", 0, x"FFFFFFFF");
        check("XOR AAAA,5555",     ALUOP_XOR, '0', '0', x"AAAAAAAA", x"55555555", 0, x"FFFFFFFF");
        check("XOR src1=src2",     ALUOP_XOR, '0', '0', x"DEADBEEF", x"DEADBEEF", 0, x"00000000");

        -- Fin de la simulation
        report "Nombre d'erreurs : " & integer'image(nb_erreurs) severity note;
        assert false report "Simulation complete!" severity failure;
        wait;

    end process;

end architecture sim;
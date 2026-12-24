library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_rf_tb is
end entity riscv_rf_tb;

architecture sim of riscv_rf_tb is

    constant CLK_PERIOD : time := 20 ns; -- 50 MHz
    constant ZERO       : std_logic_vector(XLEN-1 downto 0) := (others => '0');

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

        variable nb_erreurs : natural := 0;

        -- Valeur distincte par registre : le numéro répété sur les 4 octets
        function motif(k : natural) return std_logic_vector is
            constant octet : std_logic_vector(7 downto 0) :=
                std_logic_vector(to_unsigned(k, 8));
        begin
            return octet & octet & octet & octet;
        end function;

        function adr(k : natural) return std_logic_vector is
        begin
            return std_logic_vector(to_unsigned(k, REG_WIDTH));
        end function;

        procedure check(
            constant nom            : in string;
            constant att_ra, att_rb : in std_logic_vector(XLEN-1 downto 0)) is
            variable ok : boolean := true;
        begin
            if o_data_ra /= att_ra then
                nb_erreurs := nb_erreurs + 1;
                ok := false;
                report "ECHEC port A : " & nom
                     & " | obtenu=0x" & to_hstring(o_data_ra)
                     & " attendu=0x" & to_hstring(att_ra) severity error;
            end if;
            if o_data_rb /= att_rb then
                nb_erreurs := nb_erreurs + 1;
                ok := false;
                report "ECHEC port B : " & nom
                     & " | obtenu=0x" & to_hstring(o_data_rb)
                     & " attendu=0x" & to_hstring(att_rb) severity error;
            end if;
            if ok then
                report "PASS : " & nom
                     & " | ra=0x" & to_hstring(o_data_ra)
                     & " rb=0x" & to_hstring(o_data_rb) severity note;
            end if;
        end procedure;

        -- Entrées appliquées sur le front descendant, sorties vérifiées
        -- après le front montant suivant
        procedure cycle(
            constant nom            : in string;
            constant we             : in std_logic;
            constant aw             : in natural;
            constant dw             : in std_logic_vector(XLEN-1 downto 0);
            constant ra, rb         : in natural;
            constant att_ra, att_rb : in std_logic_vector(XLEN-1 downto 0)) is
        begin
            i_we      <= we;
            i_addr_w  <= adr(aw);
            i_data_w  <= dw;
            i_addr_ra <= adr(ra);
            i_addr_rb <= adr(rb);
            wait until rising_edge(i_clk);
            wait for 1 ns;
            check(nom, att_ra, att_rb);
            wait until falling_edge(i_clk);
        end procedure;

    begin

        wait until falling_edge(i_clk);
        i_rstn <= '1';

        -- 1. Tous les registres sont nuls après le reset
        for k in 0 to REG_NB-1 loop
            cycle("apres reset x" & integer'image(k), '0', 0, ZERO, k, k, ZERO, ZERO);
        end loop;

        -- 2. Écriture de x1 à x31, puis relecture sur les deux ports
        for k in 1 to REG_NB-1 loop
            cycle("ecriture x" & integer'image(k), '1', k, motif(k), 0, 0, ZERO, ZERO);
        end loop;
        for k in 0 to REG_NB-1 loop
            cycle("relecture " & integer'image(k), '0', 0, ZERO, k, REG_NB-1-k,
                  motif(k), motif(REG_NB-1-k));
        end loop;

        -- 3. x0 reste nul, même avec lecture et écriture simultanées
        cycle("ecriture x0 + lecture", '1', 0, x"DEADBEEF", 0, 0, ZERO, ZERO);
        cycle("x0 au cycle suivant",   '0', 0, ZERO,        0, 0, ZERO, ZERO);

        -- 4. Contournement : lecture et écriture à la même adresse
        cycle("collision port A", '1', 5, x"AAAAAAAA", 5, 6, x"AAAAAAAA", motif(6));
        cycle("collision port B", '1', 7, x"BBBBBBBB", 8, 7, motif(8),    x"BBBBBBBB");
        cycle("collision A et B", '1', 9, x"CCCCCCCC", 9, 9, x"CCCCCCCC", x"CCCCCCCC");
        cycle("valeurs conservees", '0', 0, ZERO,      5, 7, x"AAAAAAAA", x"BBBBBBBB");
        cycle("valeur x9 conservee", '0', 0, ZERO,     9, 9, x"CCCCCCCC", x"CCCCCCCC");

        -- 5. i_we = 0 : ni écriture, ni contournement
        cycle("we=0 meme adresse", '0', 10, x"FFFFFFFF", 10, 10, motif(10), motif(10));
        cycle("we=0 pas d'ecriture", '0', 0, ZERO,       10, 10, motif(10), motif(10));

        -- 6. Lecture synchrone : l'adresse seule ne change pas la sortie
        i_addr_ra <= adr(11);
        i_addr_rb <= adr(12);
        wait for 2 ns;
        check("avant le front", motif(10), motif(10));
        wait until rising_edge(i_clk);
        wait for 1 ns;
        check("apres le front", motif(11), motif(12));
        wait until falling_edge(i_clk);

        -- 7. Reset asynchrone : vérifié avant le prochain front montant
        i_rstn <= '0';
        wait for 2 ns;
        check("reset asynchrone", ZERO, ZERO);
        wait until falling_edge(i_clk);
        i_rstn <= '1';
        cycle("x1 et x31 effaces", '0', 0, ZERO, 1, 31, ZERO, ZERO);

        report "Nombre d'erreurs : " & integer'image(nb_erreurs) severity note;
        assert false report "Simulation complete!" severity failure;
        wait;

    end process;

end architecture sim;
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity riscv_pc_tb is
end entity riscv_pc_tb;

architecture sim of riscv_pc_tb is

    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal i_clk       : std_logic := '0';
    signal i_rstn      : std_logic := '0';
    signal i_stall     : std_logic := '0';
    signal i_transfert : std_logic := '0';
    signal target      : std_logic_vector(XLEN-1 downto 0) := (others => '0');
    signal o_pc        : std_logic_vector(XLEN-1 downto 0);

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

        variable nb_erreurs : natural := 0;

        procedure check(
            constant nom     : in string;
            constant attendu : in std_logic_vector(XLEN-1 downto 0)) is
        begin
            if o_pc /= attendu then
                nb_erreurs := nb_erreurs + 1;
                report "ECHEC : " & nom & " | obtenu=0x" & to_hstring(o_pc) & " attendu=0x" & to_hstring(attendu) severity error;
            else
                report "PASS  : " & nom & " | o_pc=0x" & to_hstring(o_pc) severity note;
            end if;
        end procedure;

        -- Entrées appliquées sur le front descendant, sortie vérifiée
        -- après le front montant suivant
        procedure cycle(
            constant nom       : in string;
            constant stall     : in std_logic;
            constant transfert : in std_logic;
            constant tgt       : in std_logic_vector(XLEN-1 downto 0);
            constant attendu   : in std_logic_vector(XLEN-1 downto 0)) is
        begin
            i_stall     <= stall;
            i_transfert <= transfert;
            target      <= tgt;
            wait until rising_edge(i_clk);
            wait for 1 ns;
            check(nom, attendu);
            wait until falling_edge(i_clk);
        end procedure;

    begin

        -- 1. Reset maintenu à travers des fronts d'horloge
        wait until falling_edge(i_clk);
        cycle("reset maintenu",        '0', '0', x"00000000", x"00000000");
        i_rstn <= '1';

        -- 2. Incrément normal
        cycle("increment 1",           '0', '0', x"00000000", x"00000004");
        cycle("increment 2",           '0', '0', x"00000000", x"00000008");

        -- 3. Stall sur plusieurs cycles, puis reprise
        cycle("stall 1",               '1', '0', x"00000000", x"00000008");
        cycle("stall 2",               '1', '0', x"00000000", x"00000008");
        cycle("stall 3",               '1', '0', x"00000000", x"00000008");
        cycle("reprise apres stall",   '0', '0', x"00000000", x"0000000C");

        -- 4. Transfert, puis target + 4
        cycle("transfert",             '0', '1', x"00000100", x"00000100");
        cycle("target + 4",            '0', '0', x"00000100", x"00000104");

        -- 5. Stall et transfert simultanés : le stall l'emporte
        cycle("stall + transfert",     '1', '1', x"00000200", x"00000104");
        cycle("transfert apres stall", '0', '1', x"00000200", x"00000200");

        -- 6. Transferts consécutifs
        cycle("transfert A",           '0', '1', x"00000040", x"00000040");
        cycle("transfert B",           '0', '1', x"00000080", x"00000080");

        -- 7. Débordement du compteur
        cycle("transfert au maximum",  '0', '1', x"FFFFFFFC", x"FFFFFFFC");
        cycle("retour a zero",         '0', '0', x"00000000", x"00000000");
        cycle("increment avant reset", '0', '0', x"00000000", x"00000004");

        -- 8. Reset asynchrone : vérifié avant le prochain front montant
        i_rstn <= '0';
        wait for 2 ns;
        check("reset asynchrone", x"00000000");

        -- 9. Le reset l'emporte sur le transfert
        cycle("reset + transfert",     '0', '1', x"00000100", x"00000000");
        i_rstn <= '1';
        cycle("reprise apres reset",   '0', '0', x"00000000", x"00000004");

        report "Nombre d'erreurs : " & integer'image(nb_erreurs) severity note;
        assert false report "Simulation complete!" severity failure;
        wait;

    end process;

end architecture sim;
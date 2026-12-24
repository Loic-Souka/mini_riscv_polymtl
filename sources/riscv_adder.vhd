-------------------------------------------------------------------------------
-- Project  ELE8304 : Circuits intégrés à très grande échelle
-- Polytechnique Montréal
-------------------------------------------------------------------------------
-- File     riscv_adder.vhd
-- Author   Théo Dupuis  <theo.dupuis@polymtl.ca>
-- Date     2022-08-27
-------------------------------------------------------------------------------
-- Description 	adder with ripple-carry
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity riscv_adder is
  generic (
    N : positive := 32
  );
  port (
    i_a    : in  std_logic_vector(N-1 downto 0);
    i_b    : in  std_logic_vector(N-1 downto 0);
    i_sign : in  std_logic;
    i_sub  : in  std_logic;
    o_sum  : out std_logic_vector(N downto 0)
  );
end entity riscv_adder;

architecture beh of riscv_adder is
--------------------------------------
--------- COMPLETE FROM HERE ---------

component half_adder is
  port(
    a,b : in std_logic;
    sum, cout : out std_logic
  );
  end component;

signal b_sign : std_logic_vector(N-1 downto 0);
signal carry : std_logic_vector(N+1 downto 0) ;

signal ha1_sum    : std_logic_vector(N downto 0);
signal ha1_cout   : std_logic_vector(N downto 0);
signal ha2_cout   : std_logic_vector(N downto 0);

signal a_ext      : std_logic_vector(N downto 0);
signal b_ext      : std_logic_vector(N downto 0);



begin


  
  b_sign <= not i_b when i_sub = '1' else i_b;
 
  a_ext(N-1 downto 0) <= i_a;
  a_ext(N) <= '0' when i_sign= '0' else i_a(N-1);


  b_ext(N-1 downto 0) <= b_sign;
  b_ext(N) <= i_sub when i_sign= '0' else b_sign(N-1);



  carry(0) <= i_sub;

  gen_adders: for i in 0 to N generate

   
    ha1: half_adder port map(
      a => a_ext(i),
      b => b_ext(i),
      sum => ha1_sum(i),
      cout => ha1_cout(i)

    );


    ha2: half_adder port map(
      a => ha1_sum(i),
      b => carry(i),
      sum => o_sum(i),
      cout =>ha2_cout(i)
    );

    carry(i+1) <= ha1_cout(i) or ha2_cout(i);

  end generate gen_adders;
end architecture beh;

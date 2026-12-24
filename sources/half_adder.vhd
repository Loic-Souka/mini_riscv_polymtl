library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.riscv_pkg.all;

entity half_adder is 
    port(
        a           : in std_logic;
        b           : in std_logic;
        sum         : out std_logic;
        cout        : out std_logic

    );
end entity half_adder;

architecture beh of half_adder is

begin
    sum <= a xor b ;

    cout <= a and b ;

end architecture beh;



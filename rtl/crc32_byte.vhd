library IEEE;
use IEEE.STD_LOGIC_1164.ALL;


entity crc32_byte is
    generic (
        POLY : std_logic_vector (31 downto 0) := x"EDB88320"
    );
    port(
        c : in std_logic_vector (31 downto 0);
        d : in std_logic_vector (7 downto 0);
        byte_return : out std_logic_vector (31 downto 0)
    );
end crc32_byte;

architecture Behavioral of crc32_byte is
   
begin
    process (c, d)
    variable r : std_logic_vector (31 downto 0);
    variable fb : std_logic;
    begin
            r := c;
            for i in 0 to 7 loop
                fb := r(0) xor d(i);
                r := '0' & r(31 downto 1);
                if (fb = '1') then
                    r := r xor POLY;
                end if;
            end loop;
            byte_return <= r;
    end process;

end Behavioral;

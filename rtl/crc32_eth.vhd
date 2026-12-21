library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity crc32_eth is
 port (
    clk: in std_logic;
    rst: in std_logic;
    sof: in std_logic;
    data: in std_logic_vector (7 downto 0);
    en: in std_logic;
    crc_reg: out std_logic_vector (31 downto 0);
    fcs: out std_logic_vector (31 downto 0);
    crc_ok: out std_logic
 );
end crc32_eth;

architecture Structural of crc32_eth is

    constant POLY : std_logic_vector (31 downto 0) := x"EDB88320"; 
    constant INIT : std_logic_vector (31 downto 0) := x"FFFFFFFF";
    constant RESIDUE : std_logic_vector (31 downto 0) := x"DEBB20E3";
    signal reg: std_logic_vector (31 downto 0);
    signal start: std_logic_vector (31 downto 0);
    signal byte_return: std_logic_vector (31 downto 0); 
    
begin
    
    start <= reg when sof = '0' else INIT;
    
    crc32_byte_inst : entity work.crc32_byte 
    generic map (
        POLY => POLY
    )
    port map(
        c => start,
        d => data,
        byte_return => byte_return
    );
    
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                reg <= INIT;
            else
                if en = '1' then
                    reg <= byte_return;
                end if;
            end if;
        end if;
    end process;
    
    crc_reg <= reg;
    fcs <= not reg;
    crc_ok <= '1' when reg = RESIDUE else '0';

end Structural;

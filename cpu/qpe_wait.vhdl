----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: decode hold while the QPE is busy
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;

entity qpe_wait is
    port (
        instr_i     : in  std_logic_vector(31 downto 0);
        valid_i     : in  std_logic;
        stale_i     : in  std_logic;
        flush_i     : in  std_logic;
        pipe_en_i   : in  std_logic;
        qpe_ready_i : in  std_logic;
        qpe_valid_i : in  std_logic;
        valid_o     : out std_logic;
        ready_o     : out std_logic
    );
end entity qpe_wait;

architecture rtl of qpe_wait is

    constant WAIT_INSTR : std_logic_vector(31 downto 0) := x"7C602073";

    signal is_wait  : std_logic;
    signal qpe_busy : std_logic;
    signal hold     : std_logic;

begin

    is_wait  <= '1' when instr_i = WAIT_INSTR and valid_i = '1' and stale_i = '0' and flush_i = '0' else '0';
    qpe_busy <= '1' when qpe_ready_i = '0' or qpe_valid_i = '1' else '0';
    hold     <= is_wait and qpe_busy;

    valid_o <= valid_i and not hold;
    ready_o <= pipe_en_i and not hold;

end architecture rtl;

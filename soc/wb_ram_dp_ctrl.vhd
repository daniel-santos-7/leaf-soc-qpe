----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: dual-port Wishbone RAM, SRAM macro bank control
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.leaf_soc_pkg.all;

entity wb_ram_dp_ctrl is
    generic (
        BITS : natural := 15
    );
    port (
        clk_i : in  std_logic;
        rst_i : in  std_logic;

        cyc_a_i : in  std_logic;
        stb_a_i : in  std_logic;
        we_a_i  : in  std_logic;
        sel_a_i : in  std_logic_vector(3 downto 0);
        adr_a_i : in  std_logic_vector(BITS-3 downto 0);
        ack_a_o   : out std_logic;
        stall_a_o : out std_logic;
        dat_a_o   : out std_logic_vector(31 downto 0);

        cyc_b_i : in  std_logic;
        stb_b_i : in  std_logic;
        adr_b_i : in  std_logic_vector(BITS-3 downto 0);
        ack_b_o   : out std_logic;
        stall_b_o : out std_logic;
        dat_b_o   : out std_logic_vector(31 downto 0);

        en_a_o     : out std_logic_vector(2**(BITS-2-RAM_MACRO_ADDR_BITS)-1 downto 0);
        en_b_o     : out std_logic_vector(2**(BITS-2-RAM_MACRO_ADDR_BITS)-1 downto 0);
        addr_a_o   : out std_logic_vector(RAM_MACRO_ADDR_BITS-1 downto 0);
        addr_b_o   : out std_logic_vector(RAM_MACRO_ADDR_BITS-1 downto 0);
        wmask_lo_o : out std_logic_vector(15 downto 0);
        wmask_hi_o : out std_logic_vector(15 downto 0);
        q_lo_a_i   : in  ram_half_array(0 to 2**(BITS-2-RAM_MACRO_ADDR_BITS)-1);
        q_hi_a_i   : in  ram_half_array(0 to 2**(BITS-2-RAM_MACRO_ADDR_BITS)-1);
        q_lo_b_i   : in  ram_half_array(0 to 2**(BITS-2-RAM_MACRO_ADDR_BITS)-1);
        q_hi_b_i   : in  ram_half_array(0 to 2**(BITS-2-RAM_MACRO_ADDR_BITS)-1)
    );
end entity wb_ram_dp_ctrl;

architecture rtl of wb_ram_dp_ctrl is

    constant BANK_BITS : natural := BITS - 2 - RAM_MACRO_ADDR_BITS;
    constant BANKS     : natural := 2**BANK_BITS;

    signal ram_req_a : std_logic;
    signal ram_req_b : std_logic;
    signal coll      : std_logic;
    signal ram_acc_a : std_logic;
    signal ack_reg_a : std_logic;
    signal ack_reg_b : std_logic;
    signal rd_a      : std_logic;

    signal bank_a : natural range 0 to BANKS-1;
    signal bank_b : natural range 0 to BANKS-1;
    signal sel_a  : natural range 0 to BANKS-1;
    signal sel_b  : natural range 0 to BANKS-1;

begin

    ram_req_a <= cyc_a_i and stb_a_i;
    ram_req_b <= cyc_b_i and stb_b_i;
    rd_a      <= ram_req_a and not we_a_i;

    coll      <= ram_req_a and we_a_i and ram_req_b when adr_a_i = adr_b_i else '0';
    ram_acc_a <= ram_req_a and not coll;

    addr_a_o <= adr_a_i(RAM_MACRO_ADDR_BITS-1 downto 0);
    addr_b_o <= adr_b_i(RAM_MACRO_ADDR_BITS-1 downto 0);

    bank_gt1: if BANK_BITS > 0 generate
        bank_a <= to_integer(unsigned(adr_a_i(BITS-3 downto RAM_MACRO_ADDR_BITS)));
        bank_b <= to_integer(unsigned(adr_b_i(BITS-3 downto RAM_MACRO_ADDR_BITS)));
    end generate bank_gt1;

    bank_eq1: if BANK_BITS = 0 generate
        bank_a <= 0;
        bank_b <= 0;
    end generate bank_eq1;

    wmask_lo_o(15 downto 8) <= (others => sel_a_i(1));
    wmask_lo_o( 7 downto 0) <= (others => sel_a_i(0));
    wmask_hi_o(15 downto 8) <= (others => sel_a_i(3));
    wmask_hi_o( 7 downto 0) <= (others => sel_a_i(2));

    en_gen: for b in 0 to BANKS-1 generate
        en_a_o(b) <= ram_acc_a when bank_a = b else '0';
        en_b_o(b) <= ram_req_b when bank_b = b else '0';
    end generate en_gen;

    sel_proc: process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rd_a = '1' then
                sel_a <= bank_a;
            end if;
            if ram_req_b = '1' then
                sel_b <= bank_b;
            end if;
        end if;
    end process sel_proc;

    ack_proc: process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                ack_reg_a <= '0';
                ack_reg_b <= '0';
            else
                ack_reg_a <= ram_acc_a;
                ack_reg_b <= ram_req_b;
            end if;
        end if;
    end process ack_proc;

    ack_a_o   <= ack_reg_a;
    stall_a_o <= coll;
    ack_b_o   <= ack_reg_b;
    stall_b_o <= '0';

    dat_a_o <= q_hi_a_i(sel_a) & q_lo_a_i(sel_a);
    dat_b_o <= q_hi_b_i(sel_b) & q_lo_b_i(sel_b);

end architecture rtl;

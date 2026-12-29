----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: dual-port Wishbone RAM, flip-flops or SRAM macros
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use work.leaf_soc_pkg.all;

entity wb_ram_dp is
    generic (
        BITS  : natural := 15;
        MACRO : boolean := false
    );
    port (
        clk_i : in  std_logic;
        rst_i : in  std_logic;

        dat_a_i : in  std_logic_vector(31 downto 0);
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
        dat_b_o   : out std_logic_vector(31 downto 0)
    );
end entity wb_ram_dp;

architecture rtl of wb_ram_dp is

    constant HALF_ZERO : std_logic_vector(15 downto 0) := (others => '0');

begin

    ff_gen: if not MACRO generate
        ram: entity work.wb_ram_dp_ff generic map (
            BITS => BITS
        ) port map (
            clk_i     => clk_i,
            rst_i     => rst_i,
            dat_a_i   => dat_a_i,
            cyc_a_i   => cyc_a_i,
            stb_a_i   => stb_a_i,
            we_a_i    => we_a_i,
            sel_a_i   => sel_a_i,
            adr_a_i   => adr_a_i,
            ack_a_o   => ack_a_o,
            stall_a_o => stall_a_o,
            dat_a_o   => dat_a_o,
            cyc_b_i   => cyc_b_i,
            stb_b_i   => stb_b_i,
            adr_b_i   => adr_b_i,
            ack_b_o   => ack_b_o,
            stall_b_o => stall_b_o,
            dat_b_o   => dat_b_o
        );
    end generate ff_gen;

    macro_gen: if MACRO generate
        constant BANKS : natural := 2**(BITS-2-RAM_MACRO_ADDR_BITS);

        signal en_a     : std_logic_vector(BANKS-1 downto 0);
        signal en_b     : std_logic_vector(BANKS-1 downto 0);
        signal addr_a   : std_logic_vector(RAM_MACRO_ADDR_BITS-1 downto 0);
        signal addr_b   : std_logic_vector(RAM_MACRO_ADDR_BITS-1 downto 0);
        signal wmask_lo : std_logic_vector(15 downto 0);
        signal wmask_hi : std_logic_vector(15 downto 0);
        signal q_lo_a   : ram_half_array(0 to BANKS-1);
        signal q_hi_a   : ram_half_array(0 to BANKS-1);
        signal q_lo_b   : ram_half_array(0 to BANKS-1);
        signal q_hi_b   : ram_half_array(0 to BANKS-1);
    begin
        ctrl: entity work.wb_ram_dp_ctrl generic map (
            BITS => BITS
        ) port map (
            clk_i      => clk_i,
            rst_i      => rst_i,
            cyc_a_i    => cyc_a_i,
            stb_a_i    => stb_a_i,
            we_a_i     => we_a_i,
            sel_a_i    => sel_a_i,
            adr_a_i    => adr_a_i,
            ack_a_o    => ack_a_o,
            stall_a_o  => stall_a_o,
            dat_a_o    => dat_a_o,
            cyc_b_i    => cyc_b_i,
            stb_b_i    => stb_b_i,
            adr_b_i    => adr_b_i,
            ack_b_o    => ack_b_o,
            stall_b_o  => stall_b_o,
            dat_b_o    => dat_b_o,
            en_a_o     => en_a,
            en_b_o     => en_b,
            addr_a_o   => addr_a,
            addr_b_o   => addr_b,
            wmask_lo_o => wmask_lo,
            wmask_hi_o => wmask_hi,
            q_lo_a_i   => q_lo_a,
            q_hi_a_i   => q_hi_a,
            q_lo_b_i   => q_lo_b,
            q_hi_b_i   => q_hi_b
        );

        macros: for b in 0 to BANKS-1 generate
            macro_lo: sram_dp generic map (
                ADDR_BITS => RAM_MACRO_ADDR_BITS,
                DATA_BITS => 16
            ) port map (
                clk_a   => clk_i,
                en_a    => en_a(b),
                we_a    => we_a_i,
                wmask_a => wmask_lo,
                addr_a  => addr_a,
                d_a     => dat_a_i(15 downto 0),
                q_a     => q_lo_a(b),
                clk_b   => clk_i,
                en_b    => en_b(b),
                we_b    => '0',
                wmask_b => HALF_ZERO,
                addr_b  => addr_b,
                d_b     => HALF_ZERO,
                q_b     => q_lo_b(b)
            );

            macro_hi: sram_dp generic map (
                ADDR_BITS => RAM_MACRO_ADDR_BITS,
                DATA_BITS => 16
            ) port map (
                clk_a   => clk_i,
                en_a    => en_a(b),
                we_a    => we_a_i,
                wmask_a => wmask_hi,
                addr_a  => addr_a,
                d_a     => dat_a_i(31 downto 16),
                q_a     => q_hi_a(b),
                clk_b   => clk_i,
                en_b    => en_b(b),
                we_b    => '0',
                wmask_b => HALF_ZERO,
                addr_b  => addr_b,
                d_b     => HALF_ZERO,
                q_b     => q_hi_b(b)
            );
        end generate macros;
    end generate macro_gen;

end architecture rtl;

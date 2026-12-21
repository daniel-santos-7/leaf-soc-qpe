----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: Leaf core with the QPE coprocessor
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use work.leaf_pkg.all;
use work.leaf_soc_pkg.all;

entity leaf_qpe is
    generic (
        RESET_ADDR : std_logic_vector(XLEN-1 downto 0) := (others => '0')
    );
    port (
        clk_i    : in  std_logic;
        rst_i    : in  std_logic;
        ex_irq_i : in  std_logic;
        sw_irq_i : in  std_logic;
        tm_irq_i : in  std_logic;

        inst_cyc_o   : out std_logic;
        inst_stb_o   : out std_logic;
        inst_adr_o   : out std_logic_vector(XLEN-1 downto 2);
        inst_dat_i   : in  std_logic_vector(XLEN-1 downto 0);
        inst_ack_i   : in  std_logic;
        inst_err_i   : in  std_logic;
        inst_stall_i : in  std_logic;

        data_cyc_o   : out std_logic;
        data_stb_o   : out std_logic;
        data_we_o    : out std_logic;
        data_sel_o   : out std_logic_vector(3         downto 0);
        data_adr_o   : out std_logic_vector(XLEN-1 downto 2);
        data_dat_o   : out std_logic_vector(XLEN-1 downto 0);
        data_dat_i   : in  std_logic_vector(XLEN-1 downto 0);
        data_ack_i   : in  std_logic;
        data_err_i   : in  std_logic;
        data_stall_i : in  std_logic;

        sig_i_o  : out std_logic_vector(OUT_RES_BITS-1 downto 0);
        sig_q_o  : out std_logic_vector(OUT_RES_BITS-1 downto 0);
        active_o : out std_logic
    );
end entity leaf_qpe;

architecture rtl of leaf_qpe is

    signal csr_rdata : std_logic_vector(XLEN-1 downto 0);
    signal csr_addr  : std_logic_vector(5 downto 0);
    signal csr_wdata : std_logic_vector(XLEN-1 downto 0);
    signal csr_we    : std_logic;

    signal qpe_ftw   : std_logic_vector(31 downto 0);
    signal qpe_pow   : std_logic_vector(31 downto 0);
    signal qpe_amp   : std_logic_vector(15 downto 0);
    signal qpe_env   : std_logic_vector(31 downto 0);
    signal qpe_drag  : std_logic_vector(15 downto 0);
    signal qpe_valid : std_logic;
    signal qpe_delay : std_logic_vector(23 downto 0);
    signal qpe_ready : std_logic;

    signal rf_wr_en   : std_logic;
    signal rf_wr_addr : std_logic_vector(4 downto 0);
    signal rf_wr_data : std_logic_vector(XLEN-1 downto 0);

    signal cycle   : std_logic_vector(63 downto 0);
    signal timer   : std_logic_vector(63 downto 0);
    signal instret : std_logic_vector(63 downto 0);
    signal retire  : std_logic;

begin

    u_counters: entity work.counters port map (
        clk_i     => clk_i,
        reset_i   => rst_i,
        retire_i  => retire,
        cycle_o   => cycle,
        timer_o   => timer,
        instret_o => instret
    );

    u_cpu: entity work.qpe_core generic map (
        RESET_ADDR    => RESET_ADDR,
        CSRS_MHART_ID => (others => '0'),
        REG_FILE_SIZE => 32
    ) port map (
        clk_i        => clk_i,
        reset_i      => rst_i,
        ex_irq_i     => ex_irq_i,
        sw_irq_i     => sw_irq_i,
        tm_irq_i     => tm_irq_i,
        cycle_i      => cycle,
        timer_i      => timer,
        instret_i    => instret,
        retire_o     => retire,
        cop_dat_i    => csr_rdata,
        cop_adr_o    => csr_addr,
        cop_dat_o    => csr_wdata,
        cop_we_o     => csr_we,
        rf_wr_en_o   => rf_wr_en,
        rf_wr_addr_o => rf_wr_addr,
        rf_wr_data_o => rf_wr_data,
        inst_cyc_o   => inst_cyc_o,
        inst_stb_o   => inst_stb_o,
        inst_adr_o   => inst_adr_o,
        inst_dat_i   => inst_dat_i,
        inst_ack_i   => inst_ack_i,
        inst_err_i   => inst_err_i,
        inst_stall_i => inst_stall_i,
        data_cyc_o   => data_cyc_o,
        data_stb_o   => data_stb_o,
        data_we_o    => data_we_o,
        data_sel_o   => data_sel_o,
        data_adr_o   => data_adr_o,
        data_dat_o   => data_dat_o,
        data_dat_i   => data_dat_i,
        data_ack_i   => data_ack_i,
        data_err_i   => data_err_i,
        data_stall_i => data_stall_i
    );

    u_csrs: entity work.qpe_csrs port map (
        clk_i        => clk_i,
        rst_i        => rst_i,
        addr_i       => csr_addr,
        wdata_i      => csr_wdata,
        we_i         => csr_we,
        rdata_o      => csr_rdata,
        rf_we_i      => rf_wr_en,
        rf_wr_addr_i => rf_wr_addr,
        rf_wr_data_i => rf_wr_data,
        ftw_o        => qpe_ftw,
        pow_o        => qpe_pow,
        amp_o        => qpe_amp,
        env_o        => qpe_env,
        drag_o       => qpe_drag,
        valid_o      => qpe_valid,
        delay_o      => qpe_delay,
        ready_i      => qpe_ready
    );

    u_qpe: entity work.sig_gen port map (
        clk_i    => clk_i,
        rst_i    => rst_i,
        ftw_i    => qpe_ftw,
        pow_i    => qpe_pow,
        amp_i    => qpe_amp,
        env_i    => qpe_env,
        drag_i   => qpe_drag,
        valid_i  => qpe_valid,
        delay_i  => qpe_delay,
        ready_o  => qpe_ready,
        sig_i_o  => sig_i_o,
        sig_q_o  => sig_q_o,
        active_o => active_o
    );

end architecture rtl;

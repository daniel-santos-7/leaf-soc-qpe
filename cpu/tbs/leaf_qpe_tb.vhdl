----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: testbench of the processor with the QPE, for the core's test programs
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use work.leaf_tb_pkg.all;

entity leaf_qpe_tb is
    generic (
        PROGRAM    : string;
        DUMP_FILE  : string;
        MAX_CYCLES : positive := 100000
    );
end entity leaf_qpe_tb;

architecture tb of leaf_qpe_tb is

    signal clk    : std_logic := '0';
    signal rst    : std_logic := '1';
    signal clk_en : std_logic := '1';
    signal sw_irq : std_logic;
    signal tm_irq : std_logic;
    signal wr_mem : std_logic := '0';
    signal rd_mem : std_logic := '0';
    signal halt   : std_logic;

    signal inst_cyc : std_logic;
    signal inst_stb : std_logic;
    signal inst_adr : std_logic_vector(31 downto 2);
    signal inst_dat : std_logic_vector(31 downto 0);
    signal inst_ack : std_logic;

    signal data_cyc   : std_logic;
    signal data_stb   : std_logic;
    signal data_we    : std_logic;
    signal data_sel   : std_logic_vector(3 downto 0);
    signal data_adr   : std_logic_vector(31 downto 2);
    signal data_wdata : std_logic_vector(31 downto 0);
    signal data_rdata : std_logic_vector(31 downto 0);
    signal data_ack   : std_logic;

    signal ram_dat   : std_logic_vector(31 downto 0);
    signal clint_dat : std_logic_vector(31 downto 0);
    signal clint_sel : std_logic;

begin

    dut: entity work.leaf_qpe generic map (
        RESET_ADDR => RESET_ADDR
    ) port map (
        clk_i        => clk,
        rst_i        => rst,
        ex_irq_i     => '0',
        sw_irq_i     => sw_irq,
        tm_irq_i     => tm_irq,
        inst_cyc_o   => inst_cyc,
        inst_stb_o   => inst_stb,
        inst_adr_o   => inst_adr,
        inst_dat_i   => inst_dat,
        inst_ack_i   => inst_ack,
        inst_err_i   => '0',
        inst_stall_i => '0',
        data_cyc_o   => data_cyc,
        data_stb_o   => data_stb,
        data_we_o    => data_we,
        data_sel_o   => data_sel,
        data_adr_o   => data_adr,
        data_dat_o   => data_wdata,
        data_dat_i   => data_rdata,
        data_ack_i   => data_ack,
        data_err_i   => '0',
        data_stall_i => '0',
        sig_i_o      => open,
        sig_q_o      => open,
        active_o     => open
    );

    mem: entity work.wb_ram_dual generic map (
        PROGRAM   => PROGRAM,
        DUMP_FILE => DUMP_FILE
    ) port map (
        clk_i      => clk,
        rst_i      => rst,
        inst_cyc_i => inst_cyc,
        inst_stb_i => inst_stb,
        inst_adr_i => inst_adr,
        inst_dat_o => inst_dat,
        inst_ack_o => inst_ack,
        data_cyc_i => data_cyc,
        data_stb_i => data_stb,
        data_adr_i => data_adr,
        data_sel_i => data_sel,
        data_we_i  => data_we,
        data_dat_i => data_wdata,
        data_dat_o => ram_dat,
        data_ack_o => data_ack,
        wr_mem_i   => wr_mem,
        rd_mem_i   => rd_mem,
        halt_o     => halt
    );

    clint: entity work.wb_clint port map (
        clk_i    => clk,
        rst_i    => rst,
        cyc_i    => data_cyc,
        stb_i    => data_stb,
        we_i     => data_we,
        adr_i    => data_adr,
        dat_i    => data_wdata,
        dat_o    => clint_dat,
        sel_o    => clint_sel,
        sw_irq_o => sw_irq,
        tm_irq_o => tm_irq
    );

    data_rdata <= clint_dat when clint_sel = '1' else ram_dat;

    clk <= not clk after CLK_PERIOD/2 when clk_en = '1' else '0';

    test: process
        variable cycles : natural := 0;
    begin
        wait until rising_edge(clk);
        rd_mem <= '1';
        wait until rising_edge(clk);
        rd_mem <= '0';
        rst    <= '0';

        loop
            wait until rising_edge(clk);
            exit when halt = '1';
            cycles := cycles + 1;
            assert cycles < MAX_CYCLES
                report "the program did not halt" severity failure;
        end loop;

        wait until rising_edge(clk);
        wr_mem <= '1';
        wait until rising_edge(clk);
        wr_mem <= '0';
        clk_en <= '0';
        wait;
    end process test;

end architecture tb;

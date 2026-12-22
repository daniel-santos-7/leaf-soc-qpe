----------------------------------------------------------------------
-- Leaf project
-- developed by: Daniel Santos
-- module: testbench of the core with the QPE CSRs
-- 2026
----------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.std_logic_textio.all;
use std.textio.all;
use work.leaf_tb_pkg.all;

entity qpe_core_tb is
    generic (
        PROGRAM     : string;
        EXPECTED    : string;
        BUSY_CYCLES : positive := 200;
        MAX_CYCLES  : positive := 100000
    );
end entity qpe_core_tb;

architecture tb of qpe_core_tb is

    signal clk    : std_logic := '0';
    signal rst    : std_logic := '1';
    signal clk_en : std_logic := '1';
    signal rd_mem : std_logic := '0';
    signal halt   : std_logic;

    signal cycle   : std_logic_vector(63 downto 0);
    signal timer   : std_logic_vector(63 downto 0);
    signal instret : std_logic_vector(63 downto 0);
    signal retire  : std_logic;

    signal qpe_ftw   : std_logic_vector(31 downto 0);
    signal qpe_pow   : std_logic_vector(31 downto 0);
    signal qpe_amp   : std_logic_vector(15 downto 0);
    signal qpe_drag  : std_logic_vector(15 downto 0);
    signal qpe_env   : std_logic_vector(31 downto 0);
    signal qpe_delay : std_logic_vector(23 downto 0);
    signal qpe_valid : std_logic;
    signal qpe_ready : std_logic := '1';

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

begin

    dut: entity work.qpe_core generic map (
        RESET_ADDR => RESET_ADDR
    ) port map (
        clk_i        => clk,
        reset_i      => rst,
        ex_irq_i     => '0',
        sw_irq_i     => '0',
        tm_irq_i     => '0',
        cycle_i      => cycle,
        timer_i      => timer,
        instret_i    => instret,
        retire_o     => retire,
        qpe_ftw_o    => qpe_ftw,
        qpe_pow_o    => qpe_pow,
        qpe_amp_o    => qpe_amp,
        qpe_drag_o   => qpe_drag,
        qpe_env_o    => qpe_env,
        qpe_delay_o  => qpe_delay,
        qpe_valid_o  => qpe_valid,
        qpe_ready_i  => qpe_ready,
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
        data_stall_i => '0'
    );

    counters: entity work.counters port map (
        clk_i     => clk,
        reset_i   => rst,
        retire_i  => retire,
        cycle_o   => cycle,
        timer_o   => timer,
        instret_o => instret
    );

    mem: entity work.wb_ram_dual generic map (
        PROGRAM   => PROGRAM,
        DUMP_FILE => ""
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
        data_dat_o => data_rdata,
        data_ack_o => data_ack,
        wr_mem_i   => '0',
        rd_mem_i   => rd_mem,
        halt_o     => halt
    );

    clk <= not clk after CLK_PERIOD/2 when clk_en = '1' else '0';

    ready_model: process(clk)
        variable busy : natural := 0;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                busy := 0;
            elsif qpe_valid = '1' and qpe_ready = '1' then
                busy := BUSY_CYCLES;
            elsif busy > 0 then
                busy := busy - 1;
            end if;
            if busy = 0 then
                qpe_ready <= '1';
            else
                qpe_ready <= '0';
            end if;
        end if;
    end process ready_model;

    test: process
        file expected_file  : text;
        variable row        : line;
        variable msg        : line;
        variable ftw        : std_logic_vector(31 downto 0);
        variable pow        : std_logic_vector(31 downto 0);
        variable amp        : std_logic_vector(15 downto 0);
        variable drag       : std_logic_vector(15 downto 0);
        variable env        : std_logic_vector(31 downto 0);
        variable delay      : std_logic_vector(23 downto 0);
        variable pulses     : natural := 0;
        variable errors     : natural := 0;
        variable cycles     : natural := 0;
    begin
        file_open(expected_file, EXPECTED, read_mode);

        wait until rising_edge(clk);
        rd_mem <= '1';
        wait until rising_edge(clk);
        rd_mem <= '0';
        rst    <= '0';

        loop
            wait until rising_edge(clk);
            exit when halt = '1';

            if qpe_valid = '1' and qpe_ready = '1' then
                assert not endfile(expected_file)
                    report "pulse " & integer'image(pulses) & " was not expected" severity failure;
                readline(expected_file, row);
                hread(row, ftw);
                hread(row, pow);
                hread(row, amp);
                hread(row, drag);
                hread(row, env);
                hread(row, delay);
                if qpe_ftw /= ftw or qpe_pow /= pow or qpe_amp /= amp or
                   qpe_drag /= drag or qpe_env /= env or qpe_delay /= delay then
                    write(msg, string'("got "));
                    hwrite(msg, qpe_ftw);
                    write(msg, ' ');
                    hwrite(msg, qpe_pow);
                    write(msg, ' ');
                    hwrite(msg, qpe_amp);
                    write(msg, ' ');
                    hwrite(msg, qpe_drag);
                    write(msg, ' ');
                    hwrite(msg, qpe_env);
                    write(msg, ' ');
                    hwrite(msg, qpe_delay);
                    report "pulse " & integer'image(pulses) & ": " & msg.all severity error;
                    deallocate(msg);
                    errors := errors + 1;
                end if;
                pulses := pulses + 1;
            end if;

            cycles := cycles + 1;
            assert cycles < MAX_CYCLES
                report "the program did not halt" severity failure;
        end loop;

        assert endfile(expected_file)
            report "only " & integer'image(pulses) & " pulses, more were expected" severity failure;
        assert errors = 0
            report integer'image(errors) & " wrong pulses" severity failure;
        report "ok, " & integer'image(pulses) & " pulses";
        clk_en <= '0';
        wait;
    end process test;

end architecture tb;

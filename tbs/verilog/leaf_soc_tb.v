// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module leaf_soc_tb;

    localparam CLK_PERIOD    = 10;
    localparam BAUD_PERIOD   = 8680;
    localparam RAM_JUMP_CMD  = 8'h4A;
    localparam RAM_LOAD_CMD  = 8'h4C;
    localparam RAM0_JUMP_CMD = 8'h6A;
    localparam RAM0_LOAD_CMD = 8'h6C;
    localparam OUT_BITS      = 10;
    localparam WORDS         = 2048;
    localparam [31:0] DBG_ID = 32'h4C454146;
    localparam [31:0] NOP    = 32'h00000003;
    localparam [OUT_BITS-1:0] DAC_EXT = 10'b0100100011;
    localparam TRAP_CHARS    = 29;
    localparam [8*TRAP_CHARS:1] TRAP_LINE = "! 00000001 10000000 10000000\n";
    localparam TRAP_TIMEOUT  = 1000000;

    wire clk;
    wire rst_n;
    wire rx;
    wire tx;

    wire [OUT_BITS-1:0] sig_i;
    wire [OUT_BITS-1:0] sig_q;
    wire active;
    wire dac_clk;

    wire sclk_o, sclk_oe, cs_n_o, cs_n_oe, mosi_o, mosi_oe, miso_o, miso_oe;
    wire dbg_sclk, dbg_cs_n, dbg_mosi;
    wire pad_sclk = sclk_oe ? sclk_o : dbg_sclk;
    wire pad_cs_n = cs_n_oe ? cs_n_o : dbg_cs_n;
    wire pad_mosi = mosi_oe ? mosi_o : dbg_mosi;
    wire flash_cs_n = cs_n_oe ? cs_n_o : 1'b1;
    wire flash_miso;
    wire pad_miso = miso_oe ? miso_o : (flash_miso === 1'bz ? 1'b0 : flash_miso);

    localparam [7:0] GPIO_EXT = 8'b10100101;
    wire [7:0] gpio_o, gpio_oe;
    wire [7:0] gpio_i = (gpio_o & gpio_oe) | (GPIO_EXT & ~gpio_oe);

    integer run_cycles;
    reg     dbg_test;
    reg     trap_test;
    integer t;
    integer k;
    reg [31:0] dbg_data;
    reg [31:0] dbg_stat;
    reg [63:0] dbg_early;
    reg [8*256:1] samples_file;

    leaf_soc uut (
        .clk     (clk),
        .rst_n   (rst_n),
        .rx      (rx),
        .tx      (tx),
        .sig_i   (sig_i),
        .sig_q   (sig_q),
        .active  (active),
        .dac_clk (dac_clk),
        .sclk_i  (pad_sclk),
        .sclk_o  (sclk_o),
        .sclk_oe (sclk_oe),
        .cs_n_i  (pad_cs_n),
        .cs_n_o  (cs_n_o),
        .cs_n_oe (cs_n_oe),
        .mosi_i  (pad_mosi),
        .mosi_o  (mosi_o),
        .mosi_oe (mosi_oe),
        .miso_i  (pad_miso),
        .miso_o  (miso_o),
        .miso_oe (miso_oe),
        .gpio_i  (gpio_i),
        .gpio_o  (gpio_o),
        .gpio_oe (gpio_oe),
        .dac_dat (DAC_EXT)
    );

    reg [7:0]     image [0:16*WORDS-1];
    reg [8*256:1] image_file;
    reg [8*8:1]   load;
    integer       size;
    integer       w;

    initial begin
        if (!$value$plusargs("image=%s", image_file))
            image_file = "";
        if (!$value$plusargs("load=%s", load))
            load = "";
        if (!$value$plusargs("size=%d", size))
            size = 0;
        for (w = 0; w < 16*WORDS; w = w + 1)
            image[w] = 8'h00;
        flash.load(image_file);
        if (load == "")
            $readmemh(image_file, image);
        for (w = 0; w < WORDS; w = w + 1) begin
            uut.ram1_gen_soc_ram1.\macro_gen_macros[0]_macro_lo .mem[w] = {image[4*w+1], image[4*w]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[0]_macro_hi .mem[w] = {image[4*w+3], image[4*w+2]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[1]_macro_lo .mem[w] = {image[4*(WORDS+w)+1], image[4*(WORDS+w)]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[1]_macro_hi .mem[w] = {image[4*(WORDS+w)+3], image[4*(WORDS+w)+2]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[2]_macro_lo .mem[w] = {image[4*(2*WORDS+w)+1], image[4*(2*WORDS+w)]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[2]_macro_hi .mem[w] = {image[4*(2*WORDS+w)+3], image[4*(2*WORDS+w)+2]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[3]_macro_lo .mem[w] = {image[4*(3*WORDS+w)+1], image[4*(3*WORDS+w)]};
            uut.ram1_gen_soc_ram1.\macro_gen_macros[3]_macro_hi .mem[w] = {image[4*(3*WORDS+w)+3], image[4*(3*WORDS+w)+2]};
        end
    end

    spi_flash_model flash (
        .sclk (pad_sclk),
        .cs_n (flash_cs_n),
        .mosi (pad_mosi),
        .miso (flash_miso)
    );

    dbg_host dbg (
        .clk  (clk),
        .miso (pad_miso),
        .sclk (dbg_sclk),
        .cs_n (dbg_cs_n),
        .mosi (dbg_mosi)
    );

    boot_host #(.BAUD_PERIOD(BAUD_PERIOD), .IMAGE_BYTES(16*WORDS)) boot (
        .rx (tx),
        .tx (rx)
    );

    dac_model #(.BITS(OUT_BITS)) dac (
        .dac_clk (dac_clk),
        .sig_i   (sig_i),
        .sig_q   (sig_q),
        .active  (active)
    );

    clock_reset #(.CLK_PERIOD(CLK_PERIOD)) clock (
        .clk   (clk),
        .rst_n (rst_n)
    );

    task check(input ok, input [8*80:1] msg);
        begin
            if (!ok) begin
                $display("");
                $display("leaf_soc_tb: DBG: %0s", msg);
                $finish;
            end
        end
    endtask

    task dbg_check;
        begin
            dbg.wait_cycles(4);
            dbg.id(dbg_data);
            check(dbg_data === DBG_ID, "bad ID");

            dbg.write(32'h80000000, 32'hDEADBEEF);
            dbg.read(32'h80000000, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hC0000000, "RAM0 read mismatch");

            dbg.frame(32, 64'h80000001, 10, dbg_early);
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "short frame did not report ERR");

            dbg.empty(10);
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "empty frame was not ignored");

            dbg.write(32'h80000000, 32'hDEADBEEF);
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "WRITE did not clear the result");

            dbg.command(32'h0000000E, 32'h0);
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "reserved CTRL subcommand did not report ERR");

            dbg.empty(2);
            dbg.frame(64, {32'h80000009, 32'hCAFEF00D}, 10, dbg_early);
            dbg.read(32'h80000008, dbg_data, dbg_stat);
            check(dbg_early[63] === 1'b1 && dbg_data === 32'hCAFEF00D, "command right after an empty frame was dropped");

            dbg.frame(64, {32'h80000005, 32'h12345678}, 2, dbg_early);
            dbg.frame(64, {32'h80000004, 32'h0}, 10, dbg_early);
            check(dbg_early === 64'h0, "early frame did not get the busy reply");
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "early frame was not dropped");

            dbg.frame(64, {32'h8000000D, 32'h11111111}, 1, dbg_early);
            dbg.frame(64, {32'h8000000C, 32'h0}, 10, dbg_early);
            check(dbg_early[63] === 1'b0, "READY set in a frame 1 cycle after a command");
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "command followed by a frame 1 cycle later did not run or the frame was not dropped");

            dbg.read(32'h00001000, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "ROM read did not fault");

            dbg.halt;
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "bad status after halt");

            dbg.read(32'h90000000, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "RAM1 read faulted");

            dbg.run;
            dbg.wait_cycles(512);
            boot.uart.send(RAM_JUMP_CMD);
            boot.uart.wait_byte(8'h06, 1000000);

            dbg.halt;
            dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "bad status after the second halt");
            dbg.write(32'h20FFFFFC, 32'h00000001);
            dbg.wait_cycles(512);
            boot.uart.send(RAM_JUMP_CMD);
            boot.uart.wait_byte(8'h06, 1000000);

            $display("");
            $display("leaf_soc_tb: DBG ok");
        end
    endtask

    task trap_check;
        begin
            for (k = 1; k <= 2; k = k + 1) begin
                for (t = TRAP_CHARS; t >= 1; t = t - 1)
                    boot.uart.expect(TRAP_LINE[8*t -: 8], TRAP_TIMEOUT);
                if (k == 1) begin
                    boot.uart.send(RAM_JUMP_CMD);
                    boot.uart.wait_byte(8'h06, TRAP_TIMEOUT);
                end
            end
            $display("");
            $display("leaf_soc_tb: TRAP ok");
        end
    endtask

    initial begin
        dbg_test  = $test$plusargs("dbg");
        trap_test = $test$plusargs("trap");
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;
        if ($value$plusargs("samples=%s", samples_file))
            dac.log(samples_file);
        $display("leaf_soc_tb: start");
        fork
            clock.reset(3);
            begin
                clock.wait_cycles(2);
                #1;
                dac.check_reset;
            end
        join
        clock.wait_cycles(516);
        dac.check(DAC_EXT);
        if (load == "ram1") begin
            $display("leaf_soc_tb: uploading %0d bytes into RAM1", size);
            boot.send_program(image_file, size, RAM_LOAD_CMD, RAM_JUMP_CMD);
        end else if (load == "ram0") begin
            $display("leaf_soc_tb: uploading %0d bytes into RAM0", size);
            boot.send_program(image_file, size, RAM0_LOAD_CMD, RAM0_JUMP_CMD);
        end else begin
            $display("leaf_soc_tb: RAM1 preloaded, jumping to it");
            boot.command(RAM_JUMP_CMD);
        end
        if (dbg_test)
            dbg_check;
        if (trap_test)
            trap_check;
        $display("leaf_soc_tb: program started, running %0d cycles", run_cycles);
        clock.wait_cycles(run_cycles);
        dac.close;
        $display("");
        dac.summary;
        $display("leaf_soc_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

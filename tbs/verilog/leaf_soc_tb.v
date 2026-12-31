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
    localparam [OUT_BITS-1:0] DAC_EXT = 10'b0100100011;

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
    reg [8*16:1]  test;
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

    dbg_test  dbg_t ();
    trap_test trap_t ();

    initial begin
        if (!$value$plusargs("test=%s", test))
            test = "";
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
        if (test == "dbg")
            dbg_t.run;
        else if (test == "trap")
            trap_t.run;
        else if (test != "") begin
            $display("leaf_soc_tb: unknown test %0s", test);
            $finish;
        end
        $display("leaf_soc_tb: program started, running %0d cycles", run_cycles);
        clock.wait_cycles(run_cycles);
        dac.close;
        $display("");
        dac.summary;
        $display("leaf_soc_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

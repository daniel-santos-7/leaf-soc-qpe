// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module leaf_soc_tb;

    localparam CLK_PERIOD   = 10;
    localparam BAUD_PERIOD  = 8680;
    localparam RAM_JUMP_CMD = 8'h4A;
    localparam ACK          = 8'h06;
    localparam OUT_BITS     = 10;
    localparam WORDS        = 2048;

    reg  clk;
    reg  rst_n;
    wire rx;
    wire tx;

    wire [OUT_BITS-1:0] sig_i;
    wire [OUT_BITS-1:0] sig_q;
    wire active;
    wire dac_clk;

    wire sclk_o, sclk_oe, cs_n_o, cs_n_oe, mosi_o, mosi_oe, miso_o, miso_oe;
    wire pad_sclk = sclk_oe ? sclk_o : 1'b0;
    wire pad_cs_n = cs_n_oe ? cs_n_o : 1'b1;
    wire pad_mosi = mosi_oe ? mosi_o : 1'b0;
    wire pad_miso = miso_oe ? miso_o : 1'b0;

    localparam [7:0] GPIO_EXT = 8'b10100101;
    wire [7:0] gpio_o, gpio_oe;
    wire [7:0] gpio_i = (gpio_o & gpio_oe) | (GPIO_EXT & ~gpio_oe);

    integer run_cycles;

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
        .dac_dat (10'b0100100011)
    );

    reg [31:0]    image [0:4*WORDS-1];
    reg [8*256:1] image_file;
    integer       w;

    initial begin
        if ($value$plusargs("image=%s", image_file))
            $readmemh(image_file, image);
        for (w = 0; w < WORDS; w = w + 1) begin
            uut.ram1_gen_soc_ram1.\macro_gen_macros[0]_macro_lo .mem[w] = image[w][15:0];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[0]_macro_hi .mem[w] = image[w][31:16];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[1]_macro_lo .mem[w] = image[WORDS+w][15:0];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[1]_macro_hi .mem[w] = image[WORDS+w][31:16];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[2]_macro_lo .mem[w] = image[2*WORDS+w][15:0];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[2]_macro_hi .mem[w] = image[2*WORDS+w][31:16];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[3]_macro_lo .mem[w] = image[3*WORDS+w][15:0];
            uut.ram1_gen_soc_ram1.\macro_gen_macros[3]_macro_hi .mem[w] = image[3*WORDS+w][31:16];
        end
    end

    uart_model #(.BAUD_PERIOD(BAUD_PERIOD)) uart (
        .rx (tx),
        .tx (rx)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    initial begin
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;
        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (516) @(posedge clk);
        uart.send(RAM_JUMP_CMD);
        uart.wait_byte(ACK, 20*BAUD_PERIOD);
        repeat (run_cycles) @(posedge clk);
        $finish;
    end

endmodule

// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog test harness: the converted SoC with its clock, UART, boot, debug, flash, DAC and preload routines
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module leaf_soc_harness;

    localparam CLK_PERIOD  = 10;
    localparam BAUD_PERIOD = 8680;
    localparam OUT_BITS    = 10;
    localparam WORDS       = 2048;
    localparam RAM1_BYTES  = 16*WORDS;
    localparam [OUT_BITS-1:0] DAC_EXT = 10'b0100100011;
    localparam [7:0] GPIO_EXT = 8'b10100101;

    localparam [7:0] RAM1_LOAD_CMD = 8'h4C;
    localparam [7:0] RAM1_JUMP_CMD = 8'h4A;
    localparam [7:0] RAM0_LOAD_CMD = 8'h6C;
    localparam [7:0] RAM0_JUMP_CMD = 8'h6A;
    localparam [7:0] ACK           = 8'h06;
    localparam       BLOCK_BYTES = 1024;
    localparam       ACK_TIMEOUT = 1000000;

    localparam        DBG_HALF      = 5;
    localparam [31:0] DBG_NOP       = 32'h00000003;
    localparam [31:0] DBG_CTRL_RUN  = 32'h00000002;
    localparam [31:0] DBG_CTRL_HALT = 32'h00000006;
    localparam [31:0] DBG_CTRL_ID   = 32'h0000000A;
    localparam [31:0] DBG_ID        = 32'h4C454146;

    localparam       FLASH_BITS   = 19;
    localparam [1:0] FLASH_CMD    = 2'd0;
    localparam [1:0] FLASH_ADDR   = 2'd1;
    localparam [1:0] FLASH_DATA   = 2'd2;
    localparam [1:0] FLASH_IGNORE = 2'd3;

    localparam EXPECT_MAX = 32;

    localparam DAC_SETUP  = 4;
    localparam DAC_HOLD   = 4;
    localparam DAC_SETTLE = 16;

    reg  clk;
    reg  rst_n;
    reg  rx;
    wire tx;

    wire [OUT_BITS-1:0] sig_i;
    wire [OUT_BITS-1:0] sig_q;
    wire active;
    wire dac_clk;

    wire sclk_o, sclk_oe, cs_n_o, cs_n_oe, mosi_o, mosi_oe, miso_o, miso_oe;
    reg  dbg_sclk;
    reg  dbg_cs_n;
    reg  dbg_mosi;
    wire pad_sclk   = sclk_oe ? sclk_o : dbg_sclk;
    wire pad_cs_n   = cs_n_oe ? cs_n_o : dbg_cs_n;
    wire pad_mosi   = mosi_oe ? mosi_o : dbg_mosi;
    wire flash_cs_n = cs_n_oe ? cs_n_o : 1'b1;
    wire pad_miso;

    wire [7:0] gpio_o, gpio_oe;
    wire [7:0] gpio_i = (gpio_o & gpio_oe) | (GPIO_EXT & ~gpio_oe);

    reg [7:0] image [0:RAM1_BYTES-1];
    integer   n;

    reg [7:0] uart_data;
    event     uart_received;
    integer   uart_r;
    integer   uart_s;

    reg [8*256:1] expect_lines [0:EXPECT_MAX-1];
    reg [8*256:1] expect_line;
    reg [8*256:1] expect_text;
    reg [8*256:1] expect_mask;
    reg [8*256:1] uart_tail;
    integer       expect_count;
    integer       expect_idx;
    integer       expect_fd;
    integer       expect_i;
    integer       expect_b;

    reg [7:0] boot_crc;

    integer   dbg_b;

    reg [7:0]            flash_mem [0:2**FLASH_BITS-1];
    reg [1:0]            flash_state;
    reg [4:0]            flash_bit_cnt;
    reg [6:0]            flash_cmd_reg;
    reg [22:0]           flash_addr_reg;
    reg [FLASH_BITS-1:0] flash_base;
    reg [2:0]            flash_out_bit;
    reg [FLASH_BITS-1:0] flash_out_byte;
    reg                  flash_out_en;
    reg                  flash_out_val;
    reg [7:0]            flash_value;
    integer              flash_fd;
    integer              flash_i;

    reg [8*256:1] dac_file;
    time          dac_last_change;
    time          dac_last_capture;
    integer       dac_fd;
    integer       dac_cycle;
    integer       dac_in_reset;
    integer       dac_out_reset;
    wire          dac_chk = dac_out_reset >= DAC_SETTLE;

    assign pad_miso = miso_oe ? miso_o : (flash_out_en ? flash_out_val : 1'b0);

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

    initial begin
        clk      = 1'b0;
        rst_n    = 1'b0;
        rx       = 1'b1;
        dbg_sclk = 1'b0;
        dbg_cs_n = 1'b1;
        dbg_mosi = 1'b0;
        uart_tail    = 0;
        expect_count = 0;
        expect_idx   = 0;
        expect_text  = 0;
        expect_mask  = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    task reset(input integer cycles);
        begin
            rst_n = 1'b0;
            repeat (cycles) @(posedge clk);
            rst_n = 1'b1;
        end
    endtask

    task wait_cycles(input integer cycles);
        begin
            repeat (cycles) @(posedge clk);
        end
    endtask

    task expect_select;
        begin
            expect_text = expect_lines[expect_idx];
            expect_mask = 0;
            for (expect_b = 0; expect_b < 256; expect_b = expect_b + 1)
                if (expect_text[8*expect_b+1 +: 8] != 8'h00)
                    expect_mask[8*expect_b+1 +: 8] = 8'hff;
        end
    endtask

    task expect_load(input [8*256:1] file);
        begin
            expect_fd = $fopen(file, "r");
            if (expect_fd == 0)
                $fatal(1, "harness: cannot open %0s", file);
            while (!$feof(expect_fd)) begin
                expect_line = 0;
                if ($fgets(expect_line, expect_fd) != 0) begin
                    while (expect_line[8:1] == 8'h0a || expect_line[8:1] == 8'h0d)
                        expect_line = expect_line >> 8;
                    if (expect_line != 0) begin
                        if (expect_count == EXPECT_MAX)
                            $fatal(1, "harness: %0s has more than %0d lines", file, EXPECT_MAX);
                        expect_lines[expect_count] = expect_line;
                        expect_count = expect_count + 1;
                    end
                end
            end
            $fclose(expect_fd);
            if (expect_count == 0)
                $fatal(1, "harness: %0s has no line", file);
        end
    endtask

    task run(input integer cycles, input [8*256:1] file);
        begin
            expect_count = 0;
            expect_idx   = 0;
            uart_tail    = 0;
            if (file != "") begin
                expect_load(file);
                expect_select;
            end
            for (expect_i = 0; expect_i < cycles && !(expect_count > 0 && expect_idx == expect_count); expect_i = expect_i + 1)
                @(posedge clk);
            if (expect_count > 0) begin
                $display("");
                if (expect_idx < expect_count)
                    $fatal(1, "harness: FAIL: no '%0s' (line %0d of %0s) within %0d cycles", expect_lines[expect_idx], expect_idx + 1, file, cycles);
                $display("harness: PASS: found the %0d lines of %0s", expect_count, file);
            end
        end
    endtask

    task preload(input [8*256:1] file);
        begin
            for (n = 0; n < RAM1_BYTES; n = n + 1)
                image[n] = 8'h00;
            $readmemh(file, image);
            flash_load(file);
            for (n = 0; n < WORDS; n = n + 1) begin
`include "ram1_preload.vh"
            end
        end
    endtask

    always begin
        @(negedge tx);
        #(BAUD_PERIOD/2);
        for (uart_r = 0; uart_r < 8; uart_r = uart_r + 1) begin
            #(BAUD_PERIOD);
            uart_data[uart_r] = tx;
        end
        #(BAUD_PERIOD);
        if (uart_data >= 8'h20 || uart_data == 8'h0a || uart_data == 8'h0d || uart_data == 8'h09) begin
            $write("%c", uart_data);
            $fflush;
        end
        uart_tail = {uart_tail[8*255:1], uart_data};
        if (expect_idx < expect_count && (uart_tail & expect_mask) == expect_text) begin
            expect_idx = expect_idx + 1;
            uart_tail  = 0;
            if (expect_idx < expect_count)
                expect_select;
        end
        -> uart_received;
    end

    task uart_send(input [7:0] value);
        begin
            rx = 1'b0;
            #(BAUD_PERIOD);
            for (uart_s = 0; uart_s < 8; uart_s = uart_s + 1) begin
                rx = value[uart_s];
                #(BAUD_PERIOD);
            end
            rx = 1'b1;
            #(BAUD_PERIOD);
        end
    endtask

    task uart_receive(output [7:0] value);
        begin
            @(uart_received);
            value = uart_data;
        end
    endtask

    task uart_expect(input [7:0] value, input integer timeout);
        begin
            fork : expect_fork
                begin
                    @(uart_received);
                    if (uart_data !== value) begin
                        $display("");
                        $display("harness: UART: got 0x%h, expected 0x%h", uart_data, value);
                        $fatal(1);
                    end
                    disable expect_fork;
                end
                begin
                    #(timeout);
                    $display("");
                    $display("harness: UART: no byte within %0d ns, expected 0x%h", timeout, value);
                    $fatal(1);
                end
            join
        end
    endtask

    task uart_wait_byte(input [7:0] value, input integer timeout);
        begin
            fork : wait_fork
                begin
                    @(uart_received);
                    while (uart_data !== value)
                        @(uart_received);
                    disable wait_fork;
                end
                begin
                    #(timeout);
                    $display("");
                    $display("harness: UART: no 0x%h within %0d ns", value, timeout);
                    $fatal(1);
                end
            join
        end
    endtask

    function [7:0] crc8(input [7:0] crc_in, input [7:0] value);
        integer k;
        begin
            crc8 = crc_in;
            for (k = 7; k >= 0; k = k - 1)
                crc8 = {crc8[6:0], value[k]} ^ (crc8[7] ? 8'h07 : 8'h00);
        end
    endfunction

    task boot_command(input [7:0] cmd);
        begin
            uart_send(cmd);
            uart_wait_byte(ACK, ACK_TIMEOUT);
        end
    endtask

    task boot_send_crc;
        begin
            boot_crc = crc8(boot_crc, 8'h00);
            uart_send(boot_crc);
            uart_wait_byte(ACK, ACK_TIMEOUT);
            boot_crc = 8'h00;
        end
    endtask

    task boot_send_program(input [8*256:1] file, input integer size, input [7:0] load_cmd, input [7:0] jump_cmd);
        begin
            $readmemh(file, image);
            boot_command(load_cmd);
            boot_crc = 8'h00;
            for (n = 0; n < 4; n = n + 1) begin
                uart_send((size >> (8*n)) & 8'hFF);
                boot_crc = crc8(boot_crc, (size >> (8*n)) & 8'hFF);
            end
            boot_send_crc;
            for (n = 0; n < size; n = n + 1) begin
                uart_send(image[n]);
                boot_crc = crc8(boot_crc, image[n]);
                if ((n + 1) % BLOCK_BYTES == 0)
                    boot_send_crc;
            end
            if (size % BLOCK_BYTES != 0)
                boot_send_crc;
            boot_command(jump_cmd);
        end
    endtask

    task upload_ram0(input [8*256:1] file, input integer size);
        begin
            boot_send_program(file, size, RAM0_LOAD_CMD, RAM0_JUMP_CMD);
        end
    endtask

    task upload_ram1(input [8*256:1] file, input integer size);
        begin
            boot_send_program(file, size, RAM1_LOAD_CMD, RAM1_JUMP_CMD);
        end
    endtask

    task jump_ram1;
        begin
            boot_command(RAM1_JUMP_CMD);
        end
    endtask

    task dbg_frame(input integer bits, input [63:0] data, input integer gap, output [63:0] reply);
        begin
            reply = 64'h0;
            dbg_cs_n <= 1'b0;
            wait_cycles(DBG_HALF);
            for (dbg_b = bits - 1; dbg_b >= 0; dbg_b = dbg_b - 1) begin
                dbg_mosi <= data[dbg_b];
                wait_cycles(DBG_HALF);
                reply[dbg_b] = pad_miso;
                dbg_sclk <= 1'b1;
                wait_cycles(DBG_HALF);
                dbg_sclk <= 1'b0;
            end
            wait_cycles(DBG_HALF);
            dbg_cs_n <= 1'b1;
            wait_cycles(gap);
        end
    endtask

    task dbg_empty(input integer gap);
        begin
            dbg_cs_n <= 1'b0;
            wait_cycles(2*DBG_HALF);
            dbg_cs_n <= 1'b1;
            wait_cycles(gap);
        end
    endtask

    task dbg_xfer(input [31:0] cmd, input [31:0] data, output [31:0] result, output [31:0] status);
        reg [63:0] r;
        begin
            dbg_frame(64, {cmd, data}, 2*DBG_HALF, r);
            status = r[63:32];
            result = r[31:0];
        end
    endtask

    task dbg_command(input [31:0] cmd, input [31:0] data);
        reg [63:0] r;
        begin
            dbg_frame(64, {cmd, data}, 2*DBG_HALF, r);
        end
    endtask

    task dbg_write(input [31:0] addr, input [31:0] data);
        begin
            dbg_command({addr[31:2], 2'b01}, data);
        end
    endtask

    task dbg_read(input [31:0] addr, output [31:0] data, output [31:0] status);
        begin
            dbg_command({addr[31:2], 2'b00}, 32'h0);
            dbg_xfer(DBG_NOP, 32'h0, data, status);
        end
    endtask

    task dbg_halt;
        begin
            dbg_command(DBG_CTRL_HALT, 32'h0);
        end
    endtask

    task dbg_run;
        begin
            dbg_command(DBG_CTRL_RUN, 32'h0);
        end
    endtask

    task dbg_id(output [31:0] value);
        reg [31:0] status;
        begin
            dbg_command(DBG_CTRL_ID, 32'h0);
            dbg_xfer(DBG_NOP, 32'h0, value, status);
        end
    endtask

    always @(posedge pad_sclk or posedge flash_cs_n) begin
        if (flash_cs_n) begin
            flash_state   <= FLASH_CMD;
            flash_bit_cnt <= 0;
        end else begin
            case (flash_state)
                FLASH_CMD: begin
                    flash_cmd_reg <= {flash_cmd_reg[5:0], pad_mosi};
                    if (flash_bit_cnt == 7) begin
                        flash_bit_cnt <= 0;
                        flash_state   <= ({flash_cmd_reg, pad_mosi} == 8'h03) ? FLASH_ADDR : FLASH_IGNORE;
                    end else begin
                        flash_bit_cnt <= flash_bit_cnt + 1;
                    end
                end
                FLASH_ADDR: begin
                    flash_addr_reg <= {flash_addr_reg[21:0], pad_mosi};
                    if (flash_bit_cnt == 23) begin
                        flash_base  <= {flash_addr_reg[FLASH_BITS-2:0], pad_mosi};
                        flash_state <= FLASH_DATA;
                    end else begin
                        flash_bit_cnt <= flash_bit_cnt + 1;
                    end
                end
                default: ;
            endcase
        end
    end

    always @(negedge pad_sclk or posedge flash_cs_n) begin
        if (flash_cs_n) begin
            flash_out_en   <= 1'b0;
            flash_out_bit  <= 0;
            flash_out_byte <= 0;
        end else if (flash_state == FLASH_DATA) begin
            flash_out_en   <= 1'b1;
            flash_out_val  <= flash_mem[flash_base + flash_out_byte][7 - flash_out_bit];
            flash_out_bit  <= flash_out_bit + 1;
            if (flash_out_bit == 7)
                flash_out_byte <= flash_out_byte + 1;
        end
    end

    task flash_load(input [8*256:1] file);
        begin
            for (flash_i = 0; flash_i < 2**FLASH_BITS; flash_i = flash_i + 1)
                flash_mem[flash_i] = 8'h00;
            flash_fd = $fopen(file, "r");
            flash_i  = 0;
            while ($fscanf(flash_fd, "%h", flash_value) == 1) begin
                flash_mem[flash_i] = flash_value;
                flash_i            = flash_i + 1;
            end
            $fclose(flash_fd);
        end
    endtask

    initial begin
        dac_last_change  = 0;
        dac_last_capture = 0;
        dac_fd           = 0;
        dac_cycle        = 0;
        dac_in_reset     = 0;
        dac_out_reset    = 0;
    end

    task dac_record(input [8*256:1] file);
        begin
            dac_file = file;
            dac_fd = $fopen(dac_file, "w");
            if (dac_fd == 0) begin
                $display("harness: DAC: cannot open %0s", dac_file);
                $fatal(1);
            end
            $fdisplay(dac_fd, "cycle,sig_i,sig_q");
            $fflush(dac_fd);
        end
    endtask

    always @(sig_i or sig_q or active) begin
        if (dac_chk && $time - dac_last_capture < DAC_HOLD) begin
            $display("");
            $display("harness: DAC: sig_i/sig_q/active changed %0t after the dac_clk capture edge", $time - dac_last_capture);
            $fatal(1);
        end
        dac_last_change = $time;
    end

    always @(posedge dac_clk) begin
        if (rst_n !== 1'b1) begin
            dac_in_reset  = dac_in_reset + 1;
            dac_out_reset = 0;
            if (dac_in_reset > 2 && (active !== 1'b0 || sig_i !== {OUT_BITS{1'b0}} || sig_q !== {OUT_BITS{1'b0}})) begin
                $display("");
                $display("harness: DAC: sig_i/sig_q/active = %h/%h/%b, not 0 during reset", sig_i, sig_q, active);
                $fatal(1);
            end
        end else begin
            dac_in_reset  = 0;
            dac_out_reset = dac_out_reset + 1;
        end
        if (dac_chk && $time - dac_last_change < DAC_SETUP) begin
            $display("");
            $display("harness: DAC: sig_i/sig_q/active changed %0t before the dac_clk capture edge", $time - dac_last_change);
            $fatal(1);
        end
        if (dac_chk && !active && (sig_i !== DAC_EXT || sig_q !== DAC_EXT)) begin
            $display("");
            $display("harness: DAC: sig_i/sig_q = %h/%h, not the rest value %h, while the pulse generator is idle", sig_i, sig_q, DAC_EXT);
            $fatal(1);
        end
        if (active === 1'b1 && dac_fd != 0) begin
            $fdisplay(dac_fd, "%0d,%0d,%0d", dac_cycle, $signed(sig_i), $signed(sig_q));
            $fflush(dac_fd);
        end
        dac_last_capture = $time;
        dac_cycle        = dac_cycle + 1;
    end

endmodule

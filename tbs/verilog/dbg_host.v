// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Debug bridge host: SPI frames, reads, writes and CTRL commands
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dbg_host #(
    parameter HALF = 5
) (
    input      clk,
    input      miso,
    output reg sclk,
    output reg cs_n,
    output reg mosi
);

    localparam [31:0] NOP       = 32'h00000003;
    localparam [31:0] CTRL_RUN  = 32'h00000002;
    localparam [31:0] CTRL_HALT = 32'h00000006;
    localparam [31:0] CTRL_ID   = 32'h0000000A;

    integer b;

    initial begin
        sclk = 1'b0;
        cs_n = 1'b1;
        mosi = 1'b0;
    end

    task wait_cycles(input integer cycles);
        begin
            repeat (cycles) @(posedge clk);
        end
    endtask

    task frame(input integer bits, input [63:0] tx, input integer gap, output [63:0] rx);
        begin
            rx = 64'h0;
            cs_n <= 1'b0;
            wait_cycles(HALF);
            for (b = bits - 1; b >= 0; b = b - 1) begin
                mosi <= tx[b];
                wait_cycles(HALF);
                rx[b] = miso;
                sclk <= 1'b1;
                wait_cycles(HALF);
                sclk <= 1'b0;
            end
            wait_cycles(HALF);
            cs_n <= 1'b1;
            wait_cycles(gap);
        end
    endtask

    task empty(input integer gap);
        begin
            cs_n <= 1'b0;
            wait_cycles(2*HALF);
            cs_n <= 1'b1;
            wait_cycles(gap);
        end
    endtask

    task xfer(input [31:0] cmd, input [31:0] data, output [31:0] result, output [31:0] status);
        reg [63:0] r;
        begin
            frame(64, {cmd, data}, 2*HALF, r);
            status = r[63:32];
            result = r[31:0];
        end
    endtask

    task command(input [31:0] cmd, input [31:0] data);
        reg [63:0] r;
        begin
            frame(64, {cmd, data}, 2*HALF, r);
        end
    endtask

    task write(input [31:0] addr, input [31:0] data);
        begin
            command({addr[31:2], 2'b01}, data);
        end
    endtask

    task read(input [31:0] addr, output [31:0] data, output [31:0] status);
        begin
            command({addr[31:2], 2'b00}, 32'h0);
            xfer(NOP, 32'h0, data, status);
        end
    endtask

    task halt;
        begin
            command(CTRL_HALT, 32'h0);
        end
    endtask

    task run;
        begin
            command(CTRL_RUN, 32'h0);
        end
    endtask

    task id(output [31:0] value);
        reg [31:0] status;
        begin
            command(CTRL_ID, 32'h0);
            xfer(NOP, 32'h0, value, status);
        end
    endtask

endmodule

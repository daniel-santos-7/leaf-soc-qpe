// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog SPI flash model: answers the Read command (03h) from an image loaded by a task
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module flash_model #(
    parameter BITS = 19
) (
    input  wire sclk,
    input  wire cs_n,
    input  wire mosi,
    output reg  miso,
    output reg  miso_oe
);

    localparam [1:0] CMD    = 2'd0;
    localparam [1:0] ADDR   = 2'd1;
    localparam [1:0] DATA   = 2'd2;
    localparam [1:0] IGNORE = 2'd3;

    reg [7:0]      mem [0:2**BITS-1];
    reg [1:0]      state;
    reg [4:0]      bit_cnt;
    reg [6:0]      cmd_reg;
    reg [22:0]     addr_reg;
    reg [BITS-1:0] base;
    reg [2:0]      out_bit;
    reg [BITS-1:0] out_byte;
    reg [7:0]      value;
    integer        fd;
    integer        i;

    always @(posedge sclk or posedge cs_n) begin
        if (cs_n) begin
            state   <= CMD;
            bit_cnt <= 0;
        end else begin
            case (state)
                CMD: begin
                    cmd_reg <= {cmd_reg[5:0], mosi};
                    if (bit_cnt == 7) begin
                        bit_cnt <= 0;
                        state   <= ({cmd_reg, mosi} == 8'h03) ? ADDR : IGNORE;
                    end else begin
                        bit_cnt <= bit_cnt + 1;
                    end
                end
                ADDR: begin
                    addr_reg <= {addr_reg[21:0], mosi};
                    if (bit_cnt == 23) begin
                        base  <= {addr_reg[BITS-2:0], mosi};
                        state <= DATA;
                    end else begin
                        bit_cnt <= bit_cnt + 1;
                    end
                end
                default: ;
            endcase
        end
    end

    always @(negedge sclk or posedge cs_n) begin
        if (cs_n) begin
            miso_oe  <= 1'b0;
            out_bit  <= 0;
            out_byte <= 0;
        end else if (state == DATA) begin
            miso_oe  <= 1'b1;
            miso     <= mem[base + out_byte][7 - out_bit];
            out_bit  <= out_bit + 1;
            if (out_bit == 7)
                out_byte <= out_byte + 1;
        end
    end

    task load(input [8*256:1] file);
        begin
            for (i = 0; i < 2**BITS; i = i + 1)
                mem[i] = 8'h00;
            fd = $fopen(file, "r");
            i  = 0;
            while ($fscanf(fd, "%h", value) == 1) begin
                mem[i] = value;
                i      = i + 1;
            end
            $fclose(fd);
        end
    endtask

endmodule

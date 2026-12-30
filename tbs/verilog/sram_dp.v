// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Behavioural model of the dual-port SRAM macro for simulation
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module sram_dp #(
    parameter ADDR_BITS = 11,
    parameter DATA_BITS = 16
) (
    input                      clk_a,
    input                      en_a,
    input                      we_a,
    input      [DATA_BITS-1:0] wmask_a,
    input      [ADDR_BITS-1:0] addr_a,
    input      [DATA_BITS-1:0] d_a,
    output reg [DATA_BITS-1:0] q_a,
    input                      clk_b,
    input                      en_b,
    input                      we_b,
    input      [DATA_BITS-1:0] wmask_b,
    input      [ADDR_BITS-1:0] addr_b,
    input      [DATA_BITS-1:0] d_b,
    output reg [DATA_BITS-1:0] q_b
);

    localparam WORDS = 1 << ADDR_BITS;

    reg [DATA_BITS-1:0] mem [0:WORDS-1];

    wire bad_a = en_a !== 1'b0 && (en_a !== 1'b1 || ^{we_a, addr_a} === 1'bx);
    wire bad_b = en_b !== 1'b0 && (en_b !== 1'b1 || ^{we_b, addr_b} === 1'bx);
    wire rd_a  = en_a === 1'b1 && we_a === 1'b0 && !bad_a;
    wire rd_b  = en_b === 1'b1 && we_b === 1'b0 && !bad_b;
    wire wr_a  = en_a === 1'b1 && we_a === 1'b1 && !bad_a;
    wire wr_b  = en_b === 1'b1 && we_b === 1'b1 && !bad_b;
    wire same  = addr_a === addr_b;

    integer i;
    integer j;

    initial begin
        q_a = {DATA_BITS{1'bx}};
        q_b = {DATA_BITS{1'bx}};
    end

    always @(posedge clk_a) begin
        if (bad_a) begin
            q_a <= {DATA_BITS{1'bx}};
        end else if (rd_a && wr_b && same) begin
            $display("sram_dp: %m reads and writes word %0d on its two ports in the same cycle; the read returns X", addr_a);
            q_a <= {DATA_BITS{1'bx}};
        end else if (rd_a) begin
            q_a <= mem[addr_a];
        end
        if (wr_a && wr_b && same)
            $display("sram_dp: %m writes word %0d on both ports in the same cycle; the bits both enable become X", addr_a);
        if (wr_a) begin
            for (i = 0; i < DATA_BITS; i = i + 1) begin
                if (wmask_a[i] === 1'b1 && !(wr_b && same && wmask_b[i] !== 1'b0))
                    mem[addr_a][i] <= d_a[i];
                else if (wmask_a[i] !== 1'b0)
                    mem[addr_a][i] <= 1'bx;
            end
        end
    end

    always @(posedge clk_b) begin
        if (bad_b) begin
            q_b <= {DATA_BITS{1'bx}};
        end else if (rd_b && wr_a && same) begin
            $display("sram_dp: %m reads and writes word %0d on its two ports in the same cycle; the read returns X", addr_b);
            q_b <= {DATA_BITS{1'bx}};
        end else if (rd_b) begin
            q_b <= mem[addr_b];
        end
        if (wr_b) begin
            for (j = 0; j < DATA_BITS; j = j + 1) begin
                if (wmask_b[j] === 1'b1 && !(wr_a && same && wmask_a[j] !== 1'b0))
                    mem[addr_b][j] <= d_b[j];
                else if (wmask_b[j] !== 1'b0)
                    mem[addr_b][j] <= 1'bx;
            end
        end
    end

endmodule

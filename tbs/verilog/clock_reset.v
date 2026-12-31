// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Testbench clock, with routines to drive the active-low reset and wait cycles
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module clock_reset #(
    parameter CLK_PERIOD = 10
) (
    output reg clk,
    output reg rst_n
);

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    initial rst_n = 1'b0;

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

endmodule

// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog DAC model: drives the rest value, checks sig_i/sig_q timing and reset, records active samples
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dac_model #(
    parameter                OUT_BITS = 10,
    parameter [OUT_BITS-1:0] REST     = 0,
    parameter                SETUP    = 4,
    parameter                HOLD     = 4,
    parameter                SETTLE   = 16
) (
    input  wire                rst_n,
    input  wire                dac_clk,
    input  wire [OUT_BITS-1:0] sig_i,
    input  wire [OUT_BITS-1:0] sig_q,
    input  wire                active,
    output wire [OUT_BITS-1:0] dac_dat
);

    reg [8*256:1] file_name;
    time          last_change;
    time          last_capture;
    integer       fd;
    integer       cycle;
    integer       in_reset;
    integer       out_reset;
    wire          chk = out_reset >= SETTLE;

    assign dac_dat = REST;

    initial begin
        last_change  = 0;
        last_capture = 0;
        fd           = 0;
        cycle        = 0;
        in_reset     = 0;
        out_reset    = 0;
    end

    task record(input [8*256:1] file);
        begin
            file_name = file;
            fd = $fopen(file_name, "w");
            if (fd == 0) begin
                $display("dac_model: cannot open %0s", file_name);
                $fatal(1);
            end
            $fdisplay(fd, "cycle,sig_i,sig_q");
            $fflush(fd);
        end
    endtask

    always @(sig_i or sig_q or active) begin
        if (chk && $time - last_capture < HOLD) begin
            $display("");
            $display("dac_model: sig_i/sig_q/active changed %0t after the dac_clk capture edge", $time - last_capture);
            $fatal(1);
        end
        last_change = $time;
    end

    always @(posedge dac_clk) begin
        if (rst_n !== 1'b1) begin
            in_reset  = in_reset + 1;
            out_reset = 0;
            if (in_reset > 2 && (active !== 1'b0 || sig_i !== {OUT_BITS{1'b0}} || sig_q !== {OUT_BITS{1'b0}})) begin
                $display("");
                $display("dac_model: sig_i/sig_q/active = %h/%h/%b, not 0 during reset", sig_i, sig_q, active);
                $fatal(1);
            end
        end else begin
            in_reset  = 0;
            out_reset = out_reset + 1;
        end
        if (chk && $time - last_change < SETUP) begin
            $display("");
            $display("dac_model: sig_i/sig_q/active changed %0t before the dac_clk capture edge", $time - last_change);
            $fatal(1);
        end
        if (chk && !active && (sig_i !== REST || sig_q !== REST)) begin
            $display("");
            $display("dac_model: sig_i/sig_q = %h/%h, not the rest value %h, while the pulse generator is idle", sig_i, sig_q, REST);
            $fatal(1);
        end
        if (active === 1'b1 && fd != 0) begin
            $fdisplay(fd, "%0d,%0d,%0d", cycle, $signed(sig_i), $signed(sig_q));
            $fflush(fd);
        end
        last_capture = $time;
        cycle        = cycle + 1;
    end

endmodule

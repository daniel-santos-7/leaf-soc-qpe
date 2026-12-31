// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: DAC model: captures sig_i/sig_q on dac_clk, checks reset, timing and the rest value, logs the samples
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dac_model #(
    parameter BITS  = 10,
    parameter SETUP = 4,
    parameter HOLD  = 4
) (
    input            dac_clk,
    input [BITS-1:0] sig_i,
    input [BITS-1:0] sig_q,
    input            active
);

    reg [BITS-1:0] rest;
    reg            chk;
    reg            active_reg;
    time           last_change;
    time           last_capture;
    integer        fd;
    integer        cycle;
    integer        pulses;
    integer        samples;
    integer        nonzero;

    initial begin
        rest         = {BITS{1'b0}};
        chk          = 1'b0;
        active_reg   = 1'b0;
        last_change  = 0;
        last_capture = 0;
        fd           = 0;
        cycle        = 0;
        pulses       = 0;
        samples      = 0;
        nonzero      = 0;
    end

    always @(sig_i or sig_q or active) begin
        if (chk && $time - last_capture < HOLD) begin
            $display("");
            $display("dac_model: sig_i/sig_q/active changed %0t after the dac_clk capture edge", $time - last_capture);
            $finish;
        end
        last_change = $time;
    end

    always @(posedge dac_clk) begin
        if (chk && $time - last_change < SETUP) begin
            $display("");
            $display("dac_model: sig_i/sig_q/active changed %0t before the dac_clk capture edge", $time - last_change);
            $finish;
        end
        if (chk && !active && (sig_i !== rest || sig_q !== rest)) begin
            $display("");
            $display("dac_model: sig_i/sig_q = %h/%h, not the rest value %h, while the pulse generator is idle", sig_i, sig_q, rest);
            $finish;
        end
        if (active) begin
            if (!active_reg)
                pulses = pulses + 1;
            samples = samples + 1;
            if (sig_i !== {BITS{1'b0}} || sig_q !== {BITS{1'b0}})
                nonzero = nonzero + 1;
            if (fd != 0)
                $fdisplay(fd, "%0d,%0d,%0d", cycle, $signed(sig_i), $signed(sig_q));
        end
        active_reg   = active;
        last_capture = $time;
        cycle        = cycle + 1;
    end

    task check_reset;
        begin
            if (active !== 1'b0 || sig_i !== {BITS{1'b0}} || sig_q !== {BITS{1'b0}}) begin
                $display("");
                $display("dac_model: sig_i/sig_q/active = %h/%h/%b, not 0 during reset", sig_i, sig_q, active);
                $finish;
            end
        end
    endtask

    task check(input [BITS-1:0] value);
        begin
            rest = value;
            chk  = 1'b1;
        end
    endtask

    task log(input [8*256:1] file);
        begin
            fd = $fopen(file, "w");
            if (fd == 0) begin
                $display("dac_model: cannot open %0s", file);
                $finish;
            end
            $fdisplay(fd, "cycle,sig_i,sig_q");
        end
    endtask

    task close;
        begin
            if (fd != 0)
                $fclose(fd);
            fd = 0;
        end
    endtask

    task summary;
        begin
            if (pulses > 0)
                $display("dac_model: %0d pulses, %0d samples, %0d non-zero", pulses, samples, nonzero);
        end
    endtask

endmodule

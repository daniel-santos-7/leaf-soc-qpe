// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: boot ROM trap report and return to the command loop
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module trap_tb;

    localparam       TRAP_CHARS   = 29;
    localparam [8*TRAP_CHARS:1] TRAP_LINE = "! 00000001 10000000 10000000\n";
    localparam       TRAP_TIMEOUT = 1000000;

    reg [8*256:1] image_file;
    integer       run_cycles;
    integer       t;
    integer       k;

    leaf_soc_harness soc ();

    initial begin
        if (!$value$plusargs("image=%s", image_file))
            image_file = "";
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;

        soc.preload(image_file);

        $display("trap_tb: start");
        soc.reset(3);
        soc.wait_cycles(516);
        soc.jump_ram1;
        for (k = 1; k <= 2; k = k + 1) begin
            for (t = TRAP_CHARS; t >= 1; t = t - 1)
                soc.uart_expect(TRAP_LINE[8*t -: 8], TRAP_TIMEOUT);
            if (k == 1)
                soc.jump_ram1;
        end
        $display("");
        $display("trap_tb: TRAP ok");
        $display("trap_tb: program started, running %0d cycles", run_cycles);
        soc.wait_cycles(run_cycles);
        $display("");
        $display("trap_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

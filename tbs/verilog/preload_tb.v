// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: preloads the program into RAM1, jumps to it and runs
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module preload_tb;

    reg [8*256:1] image_file;
    integer       run_cycles;

    leaf_soc_harness soc ();

    initial begin
        if (!$value$plusargs("image=%s", image_file))
            image_file = "";
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;

        soc.preload(image_file);

        $display("preload_tb: start");
        soc.reset(3);
        soc.wait_cycles(516);
        soc.jump_ram1;
        $display("preload_tb: program started, running %0d cycles", run_cycles);
        soc.wait_cycles(run_cycles);
        $display("");
        $display("preload_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

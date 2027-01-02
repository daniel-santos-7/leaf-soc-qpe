// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: loads the program (preload or boot ROM upload) and runs it
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module leaf_soc_tb;

    reg [8*256:1] image_file;
    reg [8*8:1]   load;
    integer       size;
    integer       run_cycles;

    leaf_soc_harness soc ();

    initial begin
        if (!$value$plusargs("image=%s", image_file))
            image_file = "";
        if (!$value$plusargs("load=%s", load))
            load = "preload";
        if (!$value$plusargs("size=%d", size))
            size = 0;
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;

        $display("leaf_soc_tb: start");
        soc.reset(3);
        soc.wait_cycles(516);
        if (load == "preload") begin
            soc.preload(image_file);
            soc.jump_ram1;
        end
        else begin
            soc.flash_load(image_file);
            $display("leaf_soc_tb: uploading %0d bytes into %0s", size, load);
            if (load == "ram0")
                soc.upload_ram0(image_file, size);
            else
                soc.upload_ram1(image_file, size);
        end
        $display("leaf_soc_tb: program started, running %0d cycles", run_cycles);
        soc.wait_cycles(run_cycles);
        $display("");
        $display("leaf_soc_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: loads the program (preload or boot ROM upload) and runs it
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module leaf_soc_tb;

    reg [8*256:1] image_file;
    reg [8*256:1] samples_file;
    reg [8*256:1] expect_text;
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
        if (!$value$plusargs("samples=%s", samples_file))
            samples_file = "";
        if (!$value$plusargs("expect=%s", expect_text))
            expect_text = "";

        $display("leaf_soc_tb: start");
        soc.reset(3);
        if (samples_file != "")
            soc.dac_record(samples_file);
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
        soc.run(run_cycles, expect_text);
        $display("");
        $display("leaf_soc_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

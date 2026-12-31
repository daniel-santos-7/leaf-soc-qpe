// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: debug bridge commands, framing, halt and release
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dbg_tb;

    reg [31:0] dbg_data;
    reg [31:0] dbg_stat;
    reg [63:0] dbg_early;

    task check(input ok, input [8*80:1] msg);
        begin
            if (!ok) begin
                $display("");
                $display("dbg_tb: DBG: %0s", msg);
                $finish;
            end
        end
    endtask

    reg [8*256:1] image_file;
    integer       run_cycles;

    leaf_soc_harness soc ();

    initial begin
        if (!$value$plusargs("image=%s", image_file))
            image_file = "";
        if (!$value$plusargs("cycles=%d", run_cycles))
            run_cycles = 500000;

        soc.preload(image_file);

        $display("dbg_tb: start");
        soc.reset(3);
        soc.wait_cycles(516);
        soc.jump_ram1;
        soc.wait_cycles(4);
        soc.dbg_id(dbg_data);
        check(dbg_data === soc.DBG_ID, "bad ID");

        soc.dbg_write(32'h80000000, 32'hDEADBEEF);
        soc.dbg_read(32'h80000000, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hC0000000, "RAM0 read mismatch");

        soc.dbg_frame(32, 64'h80000001, 10, dbg_early);
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "short frame did not report ERR");

        soc.dbg_empty(10);
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "empty frame was not ignored");

        soc.dbg_write(32'h80000000, 32'hDEADBEEF);
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "WRITE did not clear the result");

        soc.dbg_command(32'h0000000E, 32'h0);
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "reserved CTRL subcommand did not report ERR");

        soc.dbg_empty(2);
        soc.dbg_frame(64, {32'h80000009, 32'hCAFEF00D}, 10, dbg_early);
        soc.dbg_read(32'h80000008, dbg_data, dbg_stat);
        check(dbg_early[63] === 1'b1 && dbg_data === 32'hCAFEF00D, "command right after an empty frame was dropped");

        soc.dbg_frame(64, {32'h80000005, 32'h12345678}, 2, dbg_early);
        soc.dbg_frame(64, {32'h80000004, 32'h0}, 10, dbg_early);
        check(dbg_early === 64'h0, "early frame did not get the busy reply");
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "early frame was not dropped");

        soc.dbg_frame(64, {32'h8000000D, 32'h11111111}, 1, dbg_early);
        soc.dbg_frame(64, {32'h8000000C, 32'h0}, 10, dbg_early);
        check(dbg_early[63] === 1'b0, "READY set in a frame 1 cycle after a command");
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "command followed by a frame 1 cycle later did not run or the frame was not dropped");

        soc.dbg_read(32'h00001000, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "ROM read did not fault");

        soc.dbg_halt;
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "bad status after halt");

        soc.dbg_read(32'h90000000, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "RAM1 read faulted");

        soc.dbg_run;
        soc.wait_cycles(512);
        soc.jump_ram1;

        soc.dbg_halt;
        soc.dbg_xfer(soc.DBG_NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "bad status after the second halt");
        soc.dbg_write(32'h20FFFFFC, 32'h00000001);
        soc.wait_cycles(512);
        soc.jump_ram1;

        $display("");
        $display("dbg_tb: DBG ok");
        $display("dbg_tb: program started, running %0d cycles", run_cycles);
        soc.wait_cycles(run_cycles);
        $display("");
        $display("dbg_tb: end at %0d ns", $time);
        $finish;
    end

endmodule

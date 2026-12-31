// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog test: debug bridge commands, framing, halt and release
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dbg_test;

    localparam [7:0]  RAM_JUMP_CMD = 8'h4A;
    localparam [7:0]  ACK          = 8'h06;
    localparam        ACK_TIMEOUT  = 1000000;
    localparam [31:0] DBG_ID       = 32'h4C454146;
    localparam [31:0] NOP          = 32'h00000003;

    reg [31:0] dbg_data;
    reg [31:0] dbg_stat;
    reg [63:0] dbg_early;

    task check(input ok, input [8*80:1] msg);
        begin
            if (!ok) begin
                $display("");
                $display("leaf_soc_tb: DBG: %0s", msg);
                $finish;
            end
        end
    endtask

    task run;
        begin
            leaf_soc_tb.dbg.wait_cycles(4);
            leaf_soc_tb.dbg.id(dbg_data);
            check(dbg_data === DBG_ID, "bad ID");

            leaf_soc_tb.dbg.write(32'h80000000, 32'hDEADBEEF);
            leaf_soc_tb.dbg.read(32'h80000000, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hC0000000, "RAM0 read mismatch");

            leaf_soc_tb.dbg.frame(32, 64'h80000001, 10, dbg_early);
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "short frame did not report ERR");

            leaf_soc_tb.dbg.empty(10);
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "empty frame was not ignored");

            leaf_soc_tb.dbg.write(32'h80000000, 32'hDEADBEEF);
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "WRITE did not clear the result");

            leaf_soc_tb.dbg.command(32'h0000000E, 32'h0);
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "reserved CTRL subcommand did not report ERR");

            leaf_soc_tb.dbg.empty(2);
            leaf_soc_tb.dbg.frame(64, {32'h80000009, 32'hCAFEF00D}, 10, dbg_early);
            leaf_soc_tb.dbg.read(32'h80000008, dbg_data, dbg_stat);
            check(dbg_early[63] === 1'b1 && dbg_data === 32'hCAFEF00D, "command right after an empty frame was dropped");

            leaf_soc_tb.dbg.frame(64, {32'h80000005, 32'h12345678}, 2, dbg_early);
            leaf_soc_tb.dbg.frame(64, {32'h80000004, 32'h0}, 10, dbg_early);
            check(dbg_early === 64'h0, "early frame did not get the busy reply");
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "early frame was not dropped");

            leaf_soc_tb.dbg.frame(64, {32'h8000000D, 32'h11111111}, 1, dbg_early);
            leaf_soc_tb.dbg.frame(64, {32'h8000000C, 32'h0}, 10, dbg_early);
            check(dbg_early[63] === 1'b0, "READY set in a frame 1 cycle after a command");
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "command followed by a frame 1 cycle later did not run or the frame was not dropped");

            leaf_soc_tb.dbg.read(32'h00001000, dbg_data, dbg_stat);
            check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "ROM read did not fault");

            leaf_soc_tb.dbg.halt;
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "bad status after halt");

            leaf_soc_tb.dbg.read(32'h90000000, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "RAM1 read faulted");

            leaf_soc_tb.dbg.run;
            leaf_soc_tb.dbg.wait_cycles(512);
            leaf_soc_tb.boot.uart.send(RAM_JUMP_CMD);
            leaf_soc_tb.boot.uart.wait_byte(ACK, ACK_TIMEOUT);

            leaf_soc_tb.dbg.halt;
            leaf_soc_tb.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
            check(dbg_stat === 32'hD0000000, "bad status after the second halt");
            leaf_soc_tb.dbg.write(32'h20FFFFFC, 32'h00000001);
            leaf_soc_tb.dbg.wait_cycles(512);
            leaf_soc_tb.boot.uart.send(RAM_JUMP_CMD);
            leaf_soc_tb.boot.uart.wait_byte(ACK, ACK_TIMEOUT);

            $display("");
            $display("leaf_soc_tb: DBG ok");
        end
    endtask

endmodule

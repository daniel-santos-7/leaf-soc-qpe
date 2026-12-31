// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: debug bridge commands, framing, halt and release
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module dbg_tb;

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

    leaf_soc_env env ();

    initial begin
        env.start;
        env.dbg.wait_cycles(4);
        env.dbg.id(dbg_data);
        check(dbg_data === DBG_ID, "bad ID");

        env.dbg.write(32'h80000000, 32'hDEADBEEF);
        env.dbg.read(32'h80000000, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hC0000000, "RAM0 read mismatch");

        env.dbg.frame(32, 64'h80000001, 10, dbg_early);
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "short frame did not report ERR");

        env.dbg.empty(10);
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'hDEADBEEF && dbg_stat === 32'hA0000000, "empty frame was not ignored");

        env.dbg.write(32'h80000000, 32'hDEADBEEF);
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "WRITE did not clear the result");

        env.dbg.command(32'h0000000E, 32'h0);
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "reserved CTRL subcommand did not report ERR");

        env.dbg.empty(2);
        env.dbg.frame(64, {32'h80000009, 32'hCAFEF00D}, 10, dbg_early);
        env.dbg.read(32'h80000008, dbg_data, dbg_stat);
        check(dbg_early[63] === 1'b1 && dbg_data === 32'hCAFEF00D, "command right after an empty frame was dropped");

        env.dbg.frame(64, {32'h80000005, 32'h12345678}, 2, dbg_early);
        env.dbg.frame(64, {32'h80000004, 32'h0}, 10, dbg_early);
        check(dbg_early === 64'h0, "early frame did not get the busy reply");
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "early frame was not dropped");

        env.dbg.frame(64, {32'h8000000D, 32'h11111111}, 1, dbg_early);
        env.dbg.frame(64, {32'h8000000C, 32'h0}, 10, dbg_early);
        check(dbg_early[63] === 1'b0, "READY set in a frame 1 cycle after a command");
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hC0000000, "command followed by a frame 1 cycle later did not run or the frame was not dropped");

        env.dbg.read(32'h00001000, dbg_data, dbg_stat);
        check(dbg_data === 32'h0 && dbg_stat === 32'hA0000000, "ROM read did not fault");

        env.dbg.halt;
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "bad status after halt");

        env.dbg.read(32'h90000000, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "RAM1 read faulted");

        env.dbg.run;
        env.dbg.wait_cycles(512);
        env.boot.uart.send(RAM_JUMP_CMD);
        env.boot.uart.wait_byte(ACK, ACK_TIMEOUT);

        env.dbg.halt;
        env.dbg.xfer(NOP, 32'h0, dbg_data, dbg_stat);
        check(dbg_stat === 32'hD0000000, "bad status after the second halt");
        env.dbg.write(32'h20FFFFFC, 32'h00000001);
        env.dbg.wait_cycles(512);
        env.boot.uart.send(RAM_JUMP_CMD);
        env.boot.uart.wait_byte(ACK, ACK_TIMEOUT);

        $display("");
        $display("leaf_soc_tb: DBG ok");
        env.finish;
    end

endmodule

// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog testbench of the converted SoC: boot ROM trap report and return to the command loop
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module trap_tb;

    localparam [7:0] RAM_JUMP_CMD = 8'h4A;
    localparam [7:0] ACK          = 8'h06;
    localparam       TRAP_CHARS   = 29;
    localparam [8*TRAP_CHARS:1] TRAP_LINE = "! 00000001 10000000 10000000\n";
    localparam       TRAP_TIMEOUT = 1000000;

    integer t;
    integer k;

    leaf_soc_env env ();

    initial begin
        env.start;
        for (k = 1; k <= 2; k = k + 1) begin
            for (t = TRAP_CHARS; t >= 1; t = t - 1)
                env.boot.uart.expect(TRAP_LINE[8*t -: 8], TRAP_TIMEOUT);
            if (k == 1) begin
                env.boot.uart.send(RAM_JUMP_CMD);
                env.boot.uart.wait_byte(ACK, TRAP_TIMEOUT);
            end
        end
        $display("");
        $display("leaf_soc_tb: TRAP ok");
        env.finish;
    end

endmodule

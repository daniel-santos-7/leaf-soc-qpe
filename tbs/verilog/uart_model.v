// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Verilog UART model: prints and signals each byte received on tx, sends bytes on rx
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module uart_model #(
    parameter BAUD_PERIOD = 8680
) (
    input  wire tx,
    output reg  rx
);

    reg [7:0] data;
    event     received;
    integer   r;
    integer   s;

    initial
        rx = 1'b1;

    always begin
        @(negedge tx);
        #(BAUD_PERIOD/2);
        for (r = 0; r < 8; r = r + 1) begin
            #(BAUD_PERIOD);
            data[r] = tx;
        end
        #(BAUD_PERIOD);
        if (data >= 8'h20 || data == 8'h0a || data == 8'h0d || data == 8'h09) begin
            $write("%c", data);
            $fflush;
        end
        -> received;
    end

    task send(input [7:0] value);
        begin
            rx = 1'b0;
            #(BAUD_PERIOD);
            for (s = 0; s < 8; s = s + 1) begin
                rx = value[s];
                #(BAUD_PERIOD);
            end
            rx = 1'b1;
            #(BAUD_PERIOD);
        end
    endtask

    task receive(output [7:0] value);
        begin
            @(received);
            value = data;
        end
    endtask

    task expect_byte(input [7:0] value, input integer timeout);
        begin
            fork : expect_fork
                begin
                    @(received);
                    if (data !== value) begin
                        $display("");
                        $display("uart_model: got 0x%h, expected 0x%h", data, value);
                        $fatal(1);
                    end
                    disable expect_fork;
                end
                begin
                    #(timeout);
                    $display("");
                    $display("uart_model: no byte within %0d ns, expected 0x%h", timeout, value);
                    $fatal(1);
                end
            join
        end
    endtask

    task wait_byte(input [7:0] value, input integer timeout);
        begin
            fork : wait_fork
                begin
                    @(received);
                    while (data !== value)
                        @(received);
                    disable wait_fork;
                end
                begin
                    #(timeout);
                    $display("");
                    $display("uart_model: no 0x%h within %0d ns", value, timeout);
                    $fatal(1);
                end
            join
        end
    endtask

endmodule

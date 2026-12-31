// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: UART model: sends bytes to the SoC and prints the bytes it receives
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module uart_model #(
    parameter BAUD_PERIOD = 8680
) (
    input      rx,
    output reg tx
);

    reg [7:0] data;
    event     received;
    integer   r;
    integer   s;

    initial tx = 1'b1;

    always begin
        @(negedge rx);
        #(BAUD_PERIOD/2);
        for (r = 0; r < 8; r = r + 1) begin
            #(BAUD_PERIOD);
            data[r] = rx;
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
            tx = 1'b0;
            #(BAUD_PERIOD);
            for (s = 0; s < 8; s = s + 1) begin
                tx = value[s];
                #(BAUD_PERIOD);
            end
            tx = 1'b1;
            #(BAUD_PERIOD);
        end
    endtask

    task receive(output [7:0] value);
        begin
            @(received);
            value = data;
        end
    endtask

    task expect(input [7:0] value, input integer timeout);
        begin
            fork : expect_fork
                begin
                    @(received);
                    if (data !== value) begin
                        $display("");
                        $display("uart_model: ERROR: got 0x%h, expected 0x%h", data, value);
                        $finish;
                    end
                    disable expect_fork;
                end
                begin
                    #(timeout);
                    $display("uart_model: ERROR: no byte within %0d ns, expected 0x%h", timeout, value);
                    $finish;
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
                    $display("uart_model: ERROR: no 0x%h within %0d ns", value, timeout);
                    $finish;
                end
            join
        end
    endtask

endmodule

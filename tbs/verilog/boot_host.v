// ----------------------------------------------------------------------
// Leaf project
// developed by: Daniel Santos
// module: Host side of the boot ROM protocol: commands and program upload over the UART
// 2026
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module boot_host #(
    parameter BAUD_PERIOD = 8680,
    parameter IMAGE_BYTES = 32768
) (
    input  rx,
    output tx
);

    localparam ACK         = 8'h06;
    localparam BLOCK_BYTES = 1024;
    localparam ACK_TIMEOUT = 20*BAUD_PERIOD;

    reg [7:0] image [0:IMAGE_BYTES-1];
    reg [7:0] crc;
    integer   n;

    uart_model #(.BAUD_PERIOD(BAUD_PERIOD)) uart (
        .rx (rx),
        .tx (tx)
    );

    task command(input [7:0] cmd);
        begin
            uart.send(cmd);
            uart.wait_byte(ACK, ACK_TIMEOUT);
        end
    endtask

    function [7:0] crc8(input [7:0] crc_in, input [7:0] value);
        integer k;
        begin
            crc8 = crc_in;
            for (k = 7; k >= 0; k = k - 1)
                crc8 = {crc8[6:0], value[k]} ^ (crc8[7] ? 8'h07 : 8'h00);
        end
    endfunction

    task send_crc;
        begin
            crc = crc8(crc, 8'h00);
            uart.send(crc);
            uart.wait_byte(ACK, ACK_TIMEOUT);
            crc = 8'h00;
        end
    endtask

    task send_program(input [8*256:1] file, input integer size, input [7:0] load_cmd, input [7:0] jump_cmd);
        begin
            $readmemh(file, image);
            command(load_cmd);
            crc = 8'h00;
            for (n = 0; n < 4; n = n + 1) begin
                uart.send((size >> (8*n)) & 8'hFF);
                crc = crc8(crc, (size >> (8*n)) & 8'hFF);
            end
            send_crc;
            for (n = 0; n < size; n = n + 1) begin
                uart.send(image[n]);
                crc = crc8(crc, image[n]);
                if ((n + 1) % BLOCK_BYTES == 0)
                    send_crc;
            end
            if (size % BLOCK_BYTES != 0)
                send_crc;
            command(jump_cmd);
        end
    endtask

endmodule

// ============================================================================
// button_to_uart.v  (top module)
// Press the button -> "Button pressed!" appears in a serial terminal on the PC.
//
// Terminal settings: 115200 baud, 8 data bits, no parity, 1 stop bit (8N1).
// ============================================================================
module button_to_uart #(
    parameter integer CLK_HZ      = 50_000_000,
    parameter integer BAUD        = 115_200,
    parameter integer DEBOUNCE_MS = 10
)(
    input  wire clk,
    input  wire rst_n,      // active-low reset
    input  wire btn,        // active-high button (invert if yours is active-low)
    output wire uart_tx     // to the board's USB-UART chip (FPGA TX -> PC RX)
);

    // ------------------------------------------------------------------
    // Message to send (change it here; update MSG_LEN to match)
    // ------------------------------------------------------------------
    localparam integer MSG_LEN = 17;
    reg [7:0] msg_char;
    reg [4:0] msg_idx;
    always @(*) begin
        case (msg_idx)
            5'd0 : msg_char = "B";
            5'd1 : msg_char = "u";
            5'd2 : msg_char = "t";
            5'd3 : msg_char = "t";
            5'd4 : msg_char = "o";
            5'd5 : msg_char = "n";
            5'd6 : msg_char = " ";
            5'd7 : msg_char = "p";
            5'd8 : msg_char = "r";
            5'd9 : msg_char = "e";
            5'd10: msg_char = "s";
            5'd11: msg_char = "s";
            5'd12: msg_char = "e";
            5'd13: msg_char = "d";
            5'd14: msg_char = "!";
            5'd15: msg_char = 8'h0D;   // \r  carriage return
            5'd16: msg_char = 8'h0A;   // \n  new line
            default: msg_char = " ";
        endcase
    end

    // ------------------------------------------------------------------
    // Synchronize + debounce the button, then make a one-clock press pulse
    // ------------------------------------------------------------------
    localparam integer DB_TICKS = (CLK_HZ / 1000) * DEBOUNCE_MS;

    reg [1:0]  btn_sync;
    reg        btn_stable;
    reg        btn_prev;
    reg [31:0] db_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            btn_sync   <= 2'b00;
            btn_stable <= 1'b0;
            btn_prev   <= 1'b0;
            db_cnt     <= 32'd0;
        end else begin
            btn_sync <= {btn_sync[0], btn};
            btn_prev <= btn_stable;
            if (btn_sync[1] == btn_stable) begin
                db_cnt <= 32'd0;
            end else if (db_cnt == DB_TICKS - 1) begin
                btn_stable <= btn_sync[1];   // input held steady long enough
                db_cnt     <= 32'd0;
            end else begin
                db_cnt <= db_cnt + 32'd1;
            end
        end
    end
    wire press = btn_stable & ~btn_prev;

    // ------------------------------------------------------------------
    // Send the message one character at a time
    // ------------------------------------------------------------------
    reg  sending;
    reg  send;
    wire tx_busy;

    uart_tx #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .send(send), .data(msg_char),
        .tx(uart_tx), .busy(tx_busy)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sending <= 1'b0;
            send    <= 1'b0;
            msg_idx <= 5'd0;
        end else begin
            send <= 1'b0;
            if (!sending) begin
                if (press) begin
                    sending <= 1'b1;
                    msg_idx <= 5'd0;
                end
            end else if (!tx_busy && !send) begin
                if (msg_idx == MSG_LEN) begin
                    sending <= 1'b0;              // whole message sent
                end else begin
                    send <= 1'b1;                 // send msg_char[msg_idx]
                end
            end else if (send) begin
                msg_idx <= msg_idx + 5'd1;        // advance after handing off
            end
        end
    end
endmodule

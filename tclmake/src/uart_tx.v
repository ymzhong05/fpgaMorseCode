// ============================================================================
// uart_tx.v
// Simple UART transmitter: 8 data bits, no parity, 1 stop bit (8N1).
// Pulse `send` for one clock with a byte on `data`; `busy` is high while
// the byte is going out on `tx`.
// ============================================================================
module uart_tx #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       send,
    input  wire [7:0] data,
    output reg        tx,
    output wire       busy
);
    localparam integer CLKS_PER_BIT = CLK_HZ / BAUD;

    reg [9:0]  shift;      // {stop, data[7:0], start}
    reg [3:0]  bit_cnt;    // bits left to send
    reg [31:0] clk_cnt;

    assign busy = (bit_cnt != 0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx      <= 1'b1;            // UART line idles high
            shift   <= 10'h3FF;
            bit_cnt <= 4'd0;
            clk_cnt <= 32'd0;
        end else if (!busy) begin
            tx <= 1'b1;
            if (send) begin
                shift   <= {1'b1, data, 1'b0};
                bit_cnt <= 4'd10;
                clk_cnt <= 32'd0;
                tx      <= 1'b0;        // start bit goes out right away
            end
        end else begin
            if (clk_cnt == CLKS_PER_BIT - 1) begin
                clk_cnt <= 32'd0;
                shift   <= {1'b1, shift[9:1]};
                bit_cnt <= bit_cnt - 4'd1;
                tx      <= (bit_cnt == 1) ? 1'b1 : shift[1];
            end else begin
                clk_cnt <= clk_cnt + 32'd1;
            end
        end
    end
endmodule

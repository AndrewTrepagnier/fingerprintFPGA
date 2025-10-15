
`timescale 1ns / 1ps

// ================================================================
// CLOCK DIVIDER
// ================================================================
module clock_divider #(
    parameter DIV = 50000000  // divide by 50M -> 1Hz from 100MHz
)(
    input  wire clk_in,
    input  wire reset,
    output reg  clk_out
);
    reg [31:0] count;
    always @(posedge clk_in or posedge reset) begin
        if (reset) begin
            count   <= 0;
            clk_out <= 0;
        end else if (count == DIV/2 - 1) begin
            count   <= 0;
            clk_out <= ~clk_out;
        end else
            count <= count + 1;
    end
endmodule

// ================================================================
// DEBOUNCE
// ================================================================
module debounce #(
    parameter WIDTH = 20  // number of samples
)(
    input  wire clk,
    input  wire noisy,
    output reg  clean
);
    reg [WIDTH-1:0] shift;
    always @(posedge clk) begin
        shift <= {shift[WIDTH-2:0], noisy};
        if (&shift)
            clean <= 1;
        else if (~|shift)
            clean <= 0;
    end
endmodule

// ================================================================
// UART TRANSMITTER
// ================================================================
module uart_tx #(
    parameter CLK_FREQ = 100_000_000,  // Hz
    parameter BAUD     = 115200
)(
    input  wire clk,
    input  wire tx_start,
    input  wire [7:0] tx_data,
    output reg  tx,
    output reg  tx_busy
);
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD;
    reg [15:0] clk_count;
    reg [3:0]  bit_index;
    reg [9:0]  tx_shift;
    reg        sending;

    always @(posedge clk) begin
        if (!sending) begin
            if (tx_start) begin
                sending   <= 1;
                tx_busy   <= 1;
                tx_shift  <= {1'b1, tx_data, 1'b0}; // stop, data, start
                clk_count <= 0;
                bit_index <= 0;
                tx        <= 0;
            end else begin
                tx <= 1; // idle high
                tx_busy <= 0;
            end
        end else begin
            if (clk_count < CLKS_PER_BIT - 1)
                clk_count <= clk_count + 1;
            else begin
                clk_count <= 0;
                tx <= tx_shift[bit_index];
                bit_index <= bit_index + 1;
                if (bit_index == 9) begin
                    sending <= 0;
                    tx_busy <= 0;
                    tx <= 1;
                end
            end
        end
    end
endmodule

// ================================================================
// UART RECEIVER
// ================================================================
module uart_rx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115200
)(
    input  wire clk,
    input  wire rx,
    output reg  [7:0] rx_data,
    output reg  rx_done
);
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD;
    reg [15:0] clk_count;
    reg [3:0]  bit_index;
    reg [7:0]  rx_shift;
    reg        receiving;

    always @(posedge clk) begin
        if (!receiving) begin
            rx_done <= 0;
            if (!rx) begin
                receiving <= 1;
                clk_count <= CLKS_PER_BIT / 2;
                bit_index <= 0;
            end
        end else begin
            if (clk_count < CLKS_PER_BIT - 1)
                clk_count <= clk_count + 1;
            else begin
                clk_count <= 0;
                if (bit_index < 8) begin
                    rx_shift[bit_index] <= rx;
                    bit_index <= bit_index + 1;
                end else begin
                    receiving <= 0;
                    rx_data <= rx_shift;
                    rx_done <= 1;
                end
            end
        end
    end
endmodule

// ================================================================
// SEVEN-SEGMENT DISPLAY DRIVER (4 DIGITS)
// ================================================================
module sseg (
    input  wire clk,
    input  wire reset,
    input  wire [15:0] value,
    output reg  [6:0] seg,
    output reg  [3:0] an
);
    reg [1:0] sel;
    reg [3:0] digit;
    always @(posedge clk or posedge reset) begin
        if (reset) sel <= 0;
        else sel <= sel + 1;
    end

    always @(*) begin
        case (sel)
            2'b00: begin an = 4'b1110; digit = value[3:0]; end
            2'b01: begin an = 4'b1101; digit = value[7:4]; end
            2'b10: begin an = 4'b1011; digit = value[11:8]; end
            2'b11: begin an = 4'b0111; digit = value[15:12]; end
        endcase
    end

    always @(*) begin
        case (digit)
            4'h0: seg = 7'b1000000;
            4'h1: seg = 7'b1111001;
            4'h2: seg = 7'b0100100;
            4'h3: seg = 7'b0110000;
            4'h4: seg = 7'b0011001;
            4'h5: seg = 7'b0010010;
            4'h6: seg = 7'b0000010;
            4'h7: seg = 7'b1111000;
            4'h8: seg = 7'b0000000;
            4'h9: seg = 7'b0010000;
            4'hA: seg = 7'b0001000;
            4'hB: seg = 7'b0000011;
            4'hC: seg = 7'b1000110;
            4'hD: seg = 7'b0100001;
            4'hE: seg = 7'b0000110;
            4'hF: seg = 7'b0001110;
            default: seg = 7'b1111111;
        endcase
    end
endmodule

// ================================================================
// DCM CLOCK WRAPPER (for Nexys 100MHz -> 50MHz)
// ================================================================
module dcm_50mhz(
    input  wire clk_in,
    output wire clk_out,
    output wire locked
);
    // Xilinx primitive
    DCM_SP #(
        .CLKFX_MULTIPLY(1),
        .CLKFX_DIVIDE(2),
        .CLK_FEEDBACK("NONE")
    ) DCM_SP_inst (
        .CLKIN(clk_in),
        .CLKFX(clk_out),
        .LOCKED(locked),
        .RST(1'b0)
    );
endmodule
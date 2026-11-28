// Chapter 3: a counter that toggles led_o every 0.5 s.
module blink #(
  parameter int unsigned ClkHz = 50_000_000
) (
  input  logic clk_i,
  input  logic rst_ni,   // active low
  output logic led_o
);
  localparam int unsigned HalfPeriod = ClkHz / 2;  // clock cycles in 0.5 s

  logic [$clog2(HalfPeriod)-1:0] cnt_q;
  logic                          led_q;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      cnt_q <= '0;
      led_q <= 1'b0;
    end else if (cnt_q == HalfPeriod - 1) begin
      cnt_q <= '0;
      led_q <= ~led_q;
    end else begin
      cnt_q <= cnt_q + 1'b1;
    end
  end

  assign led_o = led_q;
endmodule

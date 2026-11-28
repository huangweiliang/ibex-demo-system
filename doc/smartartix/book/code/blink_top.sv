// Chapter 3: board top for Smart Artix. LED1 and LED2 blink alternately.
module blink_top (
  input        IO_CLK,    // 50 MHz, pin Y18
  input        IO_RST_N,  // KEY3, pin T20
  output [1:0] LED
);
  logic led;

  blink #(.ClkHz(50_000_000)) u_blink (
    .clk_i (IO_CLK),
    .rst_ni(IO_RST_N),
    .led_o (led)
  );

  assign LED = {~led, led};  // LED2 is the opposite of LED1
endmodule

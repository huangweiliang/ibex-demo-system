// Testbench for blink.sv. ClkHz = 20 so the LED toggles every 10 clock cycles.
module blink_tb;
  logic clk = 0;
  logic rst_n = 0;
  logic led;

  blink #(.ClkHz(20)) dut (.clk_i(clk), .rst_ni(rst_n), .led_o(led));

  always #5 clk = ~clk;  // 10 time units per clock period

  initial begin
    #22 rst_n = 1;       // release reset
    #400 $finish;
  end

  always @(led) $display("t=%0t  led=%b", $time, led);
endmodule

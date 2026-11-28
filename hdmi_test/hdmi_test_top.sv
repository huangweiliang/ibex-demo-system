// Smart Artix HDMI TX colour-bar test: 800x600@60Hz.
// 50 MHz -> MMCM -> 40 MHz pixel clock + 200 MHz serial clock (5x, DDR 10:1)
// -> Digilent rgb2dvi (TMDS encoder + OSERDESE2 + OBUFDS) -> HDMI TX connector.
module hdmi_test_top (
  input  logic       clk_50m,
  output logic [2:0] TMDS_DATA_p,
  output logic [2:0] TMDS_DATA_n,
  output logic       TMDS_CLK_p,
  output logic       TMDS_CLK_n
);
  logic clk_fb, clk_fb_buf, clk_pix_u, clk_ser_u, clk_pix, clk_ser, locked;

  // VCO = 50 MHz * 20 = 1000 MHz; pixel = 1000/25 = 40 MHz; serial = 1000/5 = 200 MHz
  MMCME2_BASE #(
    .CLKIN1_PERIOD   (20.0),
    .CLKFBOUT_MULT_F (20.0),
    .DIVCLK_DIVIDE   (1),
    .CLKOUT0_DIVIDE_F(25.0),
    .CLKOUT1_DIVIDE  (5)
  ) u_mmcm (
    .CLKIN1   (clk_50m),
    .CLKFBIN  (clk_fb_buf),
    .CLKFBOUT (clk_fb),
    .CLKOUT0  (clk_pix_u),
    .CLKOUT1  (clk_ser_u),
    .LOCKED   (locked),
    .PWRDWN   (1'b0),
    .RST      (1'b0),
    .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
    .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
  );

  BUFG u_fb  (.I(clk_fb),    .O(clk_fb_buf));
  BUFG u_pix (.I(clk_pix_u), .O(clk_pix));
  BUFG u_ser (.I(clk_ser_u), .O(clk_ser));

  logic       hs, vs, de;
  logic [7:0] r, g, b;

  color_bar u_bar (
    .clk(clk_pix), .hsync(hs), .vsync(vs), .de(de),
    .rgb_r(r), .rgb_g(g), .rgb_b(b)
  );

  // rgb2dvi takes pixel data as {R, B, G} (see Digilent documentation)
  rgb2dvi #(
    .kGenerateSerialClk(1'b0),
    .kRstActiveHigh    (1'b0)
  ) u_rgb2dvi (
    .TMDS_Clk_p (TMDS_CLK_p),
    .TMDS_Clk_n (TMDS_CLK_n),
    .TMDS_Data_p(TMDS_DATA_p),
    .TMDS_Data_n(TMDS_DATA_n),
    .aRst       (1'b0),
    .aRst_n     (locked),
    .vid_pData  ({r, b, g}),
    .vid_pVDE   (de),
    .vid_pHSync (hs),
    .vid_pVSync (vs),
    .PixelClk   (clk_pix),
    .SerialClk  (clk_ser)
  );
endmodule

// Smart Artix top with the 512 MB DDR3 mapped into the Ibex address space at 0x40000000.
// The DDR3 is a data device (load/store only); code still runs from the on-chip RAM.
// Pins: data/pins_smartartix.xdc (board) + the MIG IP (DDR3, from rtl/fpga/ddr3/mig.prj).
module top_smartartix_ddr3 #(
  parameter SRAMInitFile = ""
) (
  input        IO_CLK,    // 50 MHz oscillator
  input        IO_RST_N,  // KEY3, active low
  input  [1:0] KEY,       // KEY1, KEY2 (active low)
  output [1:0] LED,       // LED1, LED2 (active high)
  output [5:0] GPO_HDR,
  input        UART_RX,
  output       UART_TX,
  input        SPI_RX,
  output       SPI_TX,
  output       SPI_SCK,

  inout  [15:0] ddr3_dq,
  inout  [1:0]  ddr3_dqs_n,
  inout  [1:0]  ddr3_dqs_p,
  output [14:0] ddr3_addr,
  output [2:0]  ddr3_ba,
  output        ddr3_ras_n,
  output        ddr3_cas_n,
  output        ddr3_we_n,
  output        ddr3_reset_n,
  output [0:0]  ddr3_ck_p,
  output [0:0]  ddr3_ck_n,
  output [0:0]  ddr3_cke,
  output [1:0]  ddr3_dm,
  output [0:0]  ddr3_odt
);

  logic clk_sys, clk_200, rst_sys_n;
  logic [7:0] gp_o;

  logic        ext_req, ext_we, ext_rvalid;
  logic [31:0] ext_addr, ext_wdata, ext_rdata;
  logic [ 3:0] ext_be;

  logic        calib_ui, ui_clk, ui_rst;
  logic [1:0]  calib_sync;
  always_ff @(posedge clk_sys) calib_sync <= {calib_sync[0], calib_ui};

  ibex_demo_system #(
    .GpiWidth     ( 8            ),
    .GpoWidth     ( 8            ),
    .PwmWidth     ( 12           ),
    .SRAMInitFile ( SRAMInitFile )
  ) u_ibex_demo_system (
    .clk_sys_i (clk_sys),
    .rst_sys_ni(rst_sys_n),
    .gp_i      ({5'b0, calib_sync[1], ~KEY}),  // bit 2 = DDR3 calibrated
    .uart_rx_i (UART_RX),

    .gp_o     (gp_o),
    .pwm_o    (),
    .uart_tx_o(UART_TX),

    .spi_rx_i (SPI_RX),
    .spi_tx_o (SPI_TX),
    .spi_sck_o(SPI_SCK),

    .ext_req_o   (ext_req),
    .ext_addr_o  (ext_addr),
    .ext_we_o    (ext_we),
    .ext_be_o    (ext_be),
    .ext_wdata_o (ext_wdata),
    .ext_rvalid_i(ext_rvalid),
    .ext_rdata_i (ext_rdata),

    .trst_ni(1'b1),
    .tms_i  (1'b0),
    .tck_i  (1'b0),
    .td_i   (1'b0),
    .td_o   ()
  );

  assign LED     = gp_o[1:0];
  assign GPO_HDR = gp_o[7:2];

  clkgen_smartartix_ddr3 clkgen (
    .IO_CLK,
    .IO_RST_N,
    .clk_sys,
    .clk_200,
    .rst_sys_n
  );

  logic [28:0]  app_addr;
  logic [2:0]   app_cmd;
  logic         app_en, app_rdy, app_wdf_end, app_wdf_wren, app_wdf_rdy;
  logic [127:0] app_wdf_data, app_rd_data;
  logic [15:0]  app_wdf_mask;
  logic         app_rd_data_end, app_rd_data_valid;

  ddr3_bridge u_ddr3_bridge (
    .clk_i   (clk_sys),
    .rst_ni  (rst_sys_n),
    .req_i   (ext_req),
    .addr_i  (ext_addr),
    .we_i    (ext_we),
    .be_i    (ext_be),
    .wdata_i (ext_wdata),
    .rvalid_o(ext_rvalid),
    .rdata_o (ext_rdata),

    .ui_clk,
    .ui_rst,
    .init_calib_complete_i(calib_ui),
    .app_addr,
    .app_cmd,
    .app_en,
    .app_rdy,
    .app_wdf_data,
    .app_wdf_end,
    .app_wdf_mask,
    .app_wdf_wren,
    .app_wdf_rdy,
    .app_rd_data,
    .app_rd_data_valid
  );

  mig_7series_0 u_mig (
    .ddr3_addr    (ddr3_addr),
    .ddr3_ba      (ddr3_ba),
    .ddr3_cas_n   (ddr3_cas_n),
    .ddr3_ck_n    (ddr3_ck_n),
    .ddr3_ck_p    (ddr3_ck_p),
    .ddr3_cke     (ddr3_cke),
    .ddr3_ras_n   (ddr3_ras_n),
    .ddr3_we_n    (ddr3_we_n),
    .ddr3_dq      (ddr3_dq),
    .ddr3_dqs_n   (ddr3_dqs_n),
    .ddr3_dqs_p   (ddr3_dqs_p),
    .ddr3_reset_n (ddr3_reset_n),
    .ddr3_dm      (ddr3_dm),
    .ddr3_odt     (ddr3_odt),
    .init_calib_complete(calib_ui),

    .app_addr         (app_addr),
    .app_cmd          (app_cmd),
    .app_en           (app_en),
    .app_wdf_data     (app_wdf_data),
    .app_wdf_end      (app_wdf_end),
    .app_wdf_wren     (app_wdf_wren),
    .app_wdf_mask     (app_wdf_mask),
    .app_rd_data      (app_rd_data),
    .app_rd_data_end  (app_rd_data_end),
    .app_rd_data_valid(app_rd_data_valid),
    .app_rdy          (app_rdy),
    .app_wdf_rdy      (app_wdf_rdy),
    .app_sr_req       (1'b0),
    .app_ref_req      (1'b0),
    .app_zq_req       (1'b0),
    .app_sr_active    (),
    .app_ref_ack      (),
    .app_zq_ack       (),
    .ui_clk           (ui_clk),
    .ui_clk_sync_rst  (ui_rst),

    .sys_clk_i (clk_200),
    .sys_rst   (rst_sys_n)
  );

endmodule

// 50 MHz and 200 MHz from the PLL (VCO = 50 * 24 = 1200 MHz).
module clkgen_smartartix_ddr3 (
  input  IO_CLK,
  input  IO_RST_N,
  output clk_sys,
  output clk_200,
  output rst_sys_n
);
  logic locked_pll;
  logic io_clk_buf;
  logic clk_50_buf, clk_50_unbuf, clk_200_buf, clk_200_unbuf;
  logic clk_fb_buf, clk_fb_unbuf;

  IBUF io_clk_ibuf (.I(IO_CLK), .O(io_clk_buf));

  PLLE2_ADV #(
    .BANDWIDTH          ("OPTIMIZED"),
    .COMPENSATION       ("ZHOLD"),
    .STARTUP_WAIT       ("FALSE"),
    .DIVCLK_DIVIDE      (1),
    .CLKFBOUT_MULT      (24),
    .CLKFBOUT_PHASE     (0.000),
    .CLKOUT0_DIVIDE     (24),
    .CLKOUT0_PHASE      (0.000),
    .CLKOUT0_DUTY_CYCLE (0.500),
    .CLKOUT1_DIVIDE     (6),
    .CLKOUT1_PHASE      (0.000),
    .CLKOUT1_DUTY_CYCLE (0.500),
    .CLKIN1_PERIOD      (20.000)
  ) pll (
    .CLKFBOUT (clk_fb_unbuf),
    .CLKOUT0  (clk_50_unbuf),
    .CLKOUT1  (clk_200_unbuf),
    .CLKOUT2  (), .CLKOUT3 (), .CLKOUT4 (), .CLKOUT5 (),
    .CLKFBIN  (clk_fb_buf),
    .CLKIN1   (io_clk_buf),
    .CLKIN2   (1'b0),
    .CLKINSEL (1'b1),
    .DADDR    (7'h0), .DCLK (1'b0), .DEN (1'b0), .DI (16'h0),
    .DO       (), .DRDY (), .DWE (1'b0),
    .LOCKED   (locked_pll),
    .PWRDWN   (1'b0),
    .RST      (1'b0));

  BUFG clk_fb_bufg  (.I(clk_fb_unbuf),  .O(clk_fb_buf));
  BUFG clk_50_bufg  (.I(clk_50_unbuf),  .O(clk_50_buf));
  BUFG clk_200_bufg (.I(clk_200_unbuf), .O(clk_200_buf));

  assign clk_sys   = clk_50_buf;
  assign clk_200   = clk_200_buf;
  assign rst_sys_n = locked_pll & IO_RST_N;
endmodule

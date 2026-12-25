// DDR3 read/write test for Smart Artix (MT41K256M16, 512 MB). Based on the HelloFPGA experiment 16.
// ILA removed; LED1 = error (on = data mismatch), LED2 = init_calib_complete (on = DDR3 ready).
// 29-bit app address = 512 MB.
`timescale 1ps/1ps
module ddr3_test_top
(
   // Inouts
   inout [15:0]                       ddr3_dq,
   inout [1:0]                        ddr3_dqs_n,
   inout [1:0]                        ddr3_dqs_p,
   // Outputs
   output [14:0]                     ddr3_addr,
   output [2:0]                      ddr3_ba,
   output                            ddr3_ras_n,
   output                            ddr3_cas_n,
   output                            ddr3_we_n,
   output                            ddr3_reset_n,
   output [0:0]                      ddr3_ck_p,
   output [0:0]                      ddr3_ck_n,
   output [0:0]                      ddr3_cke,
   output [1:0]                      ddr3_dm,
   output [0:0]                      ddr3_odt,
   //system clock 50Mhz on board
   input                             sys_clk, 
   output                           init_calib_complete,
   output                           error,
   input                           rst_n
 );
  localparam nCK_PER_CLK           = 4;
  localparam DQ_WIDTH              = 16;
  localparam ADDR_WIDTH            = 29;
  localparam DATA_WIDTH            = 16;
  localparam PAYLOAD_WIDTH         = 16;
  localparam APP_DATA_WIDTH        = 2 * nCK_PER_CLK * PAYLOAD_WIDTH;
  localparam APP_MASK_WIDTH        = APP_DATA_WIDTH / 8;
  // Wire declarations
  wire [ADDR_WIDTH-1:0]                 app_addr;
  wire [2:0]                            app_cmd;
  wire                                  app_en;
  wire                                  app_rdy;
  wire [APP_DATA_WIDTH-1:0]             app_rd_data;
  wire                                  app_rd_data_end;
  wire                                  app_rd_data_valid;
  wire [APP_DATA_WIDTH-1:0]             app_wdf_data;
  wire                                  app_wdf_end;
  wire [APP_MASK_WIDTH-1:0]             app_wdf_mask;
  wire                                  app_wdf_rdy;
  wire                                  app_sr_active;
  wire                                  app_ref_ack;
  wire                                  app_zq_ack;
  wire                                  app_wdf_wren;
  wire                                  clk;
  wire                                  rst;
  wire clk_200Mhz;
 clk_wiz_0 clk_refm0
 (
    // Clock out ports
    .clk_out1(clk_200Mhz),         // output clk_out1
    // Status and control signals
    .resetn(rst_n),             // input reset
   // Clock in ports
    .clk_in1(sys_clk)        // input clk_in1
  ); 
 mig_7series_0 u_ddr3
 (  
    // Memory interface ports
    .ddr3_addr                      (ddr3_addr),
    .ddr3_ba                        (ddr3_ba),
    .ddr3_cas_n                     (ddr3_cas_n),
    .ddr3_ck_n                      (ddr3_ck_n),
    .ddr3_ck_p                      (ddr3_ck_p),
    .ddr3_cke                       (ddr3_cke),
    .ddr3_ras_n                     (ddr3_ras_n),
    .ddr3_we_n                      (ddr3_we_n),
    .ddr3_dq                        (ddr3_dq),
    .ddr3_dqs_n                     (ddr3_dqs_n),
    .ddr3_dqs_p                     (ddr3_dqs_p),
    .ddr3_reset_n                   (ddr3_reset_n),
    .init_calib_complete            (init_calib_complete),
    .ddr3_dm                        (ddr3_dm),
    .ddr3_odt                       (ddr3_odt),
    // Application interface ports
    .app_addr                       (app_addr),
    .app_cmd                        (app_cmd),
    .app_en                         (app_en),
    .app_wdf_data                   (app_wdf_data),
    .app_wdf_end                    (app_wdf_end),
    .app_wdf_wren                   (app_wdf_wren),
    .app_rd_data                    (app_rd_data),
    .app_rd_data_end                (app_rd_data_end),
    .app_rd_data_valid              (app_rd_data_valid),
    .app_rdy                        (app_rdy),
    .app_wdf_rdy                    (app_wdf_rdy),
    .app_sr_req                     (1'b0),
    .app_ref_req                    (1'b0),
    .app_zq_req                     (1'b0),
    .app_sr_active                  (app_sr_active),
    .app_ref_ack                    (app_ref_ack),
    .app_zq_ack                     (app_zq_ack),
    .ui_clk                         (clk),
    .ui_clk_sync_rst                (rst),
    .app_wdf_mask                   (app_wdf_mask),
    // System Clock Ports
    .sys_clk_i                    (clk_200Mhz),
    .sys_rst                        (rst_n)
);
// End of User Design top instance
wire wr_burst_data_req;
wire wr_burst_finish;
wire rd_burst_finish;
wire rd_burst_req;
wire wr_burst_req;
wire[9:0] rd_burst_len;
wire[9:0] wr_burst_len;
wire[28:0] rd_burst_addr;
wire[28:0] wr_burst_addr;
wire rd_burst_data_valid;
wire[APP_DATA_WIDTH - 1 : 0] rd_burst_data;
wire[APP_DATA_WIDTH - 1 : 0] wr_burst_data;
 mem_burst
#(
	.MEM_DATA_BITS(APP_DATA_WIDTH),
	.ADDR_BITS(ADDR_WIDTH)
)
mem_burst_m0
(
    .rst(rst),                                
    .mem_clk(clk),                          
    .rd_burst_req(rd_burst_req),              
    .wr_burst_req(wr_burst_req),               
    .rd_burst_len(rd_burst_len),              
    .wr_burst_len(wr_burst_len),             
    .rd_burst_addr(rd_burst_addr),             
    .wr_burst_addr(wr_burst_addr),              
    .rd_burst_data_valid(rd_burst_data_valid),  
    .wr_burst_data_req(wr_burst_data_req),      
    .rd_burst_data(rd_burst_data),              
    .wr_burst_data(wr_burst_data),             
    .rd_burst_finish(rd_burst_finish),         
    .wr_burst_finish(wr_burst_finish),         
    .burst_finish(),                             
    ///////////////////
    .app_addr(app_addr),
    .app_cmd(app_cmd),
    .app_en(app_en),
    .app_wdf_data(app_wdf_data),
    .app_wdf_end(app_wdf_end),
    .app_wdf_mask(app_wdf_mask),
    .app_wdf_wren(app_wdf_wren),
    .app_rd_data(app_rd_data),
    .app_rd_data_end(app_rd_data_end),
    .app_rd_data_valid(app_rd_data_valid),
    .app_rdy(app_rdy),
    .app_wdf_rdy(app_wdf_rdy),
    .ui_clk_sync_rst(),  
    .init_calib_complete(init_calib_complete)
);
 mem_test
#(
	.MEM_DATA_BITS(APP_DATA_WIDTH),
	.ADDR_BITS(ADDR_WIDTH)
)
 mem_test_m0
(
	.rst(rst),                                
	.mem_clk(clk),                               
	.rd_burst_req(rd_burst_req),                       
	.wr_burst_req(wr_burst_req),                         
	.rd_burst_len(rd_burst_len),                   
	.wr_burst_len(wr_burst_len),                     
	.rd_burst_addr(rd_burst_addr),        
	.wr_burst_addr(wr_burst_addr),        
	.rd_burst_data_valid(rd_burst_data_valid),                 
	.wr_burst_data_req(wr_burst_data_req),                    
	.rd_burst_data(rd_burst_data),  
	.wr_burst_data(wr_burst_data),    
	.rd_burst_finish(rd_burst_finish),                    
	.wr_burst_finish(wr_burst_finish),                     
	.error(error)
);
endmodule

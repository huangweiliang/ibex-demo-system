// Bridge from the Ibex demo-system bus (32-bit, 50 MHz clk_i) to the Xilinx MIG 7-series
// native app interface (128-bit, ui_clk). One access at a time; the answer (rvalid) comes
// when the DDR3 transaction is done, after calibration. Clock crossing uses toggle handshakes.
//
// Address: byte address within the 512 MiB; MIG app_addr = {1'b0, a[28:4], 3'b000}
// (16-bit DDR3, BL8 = 16 bytes per burst). 32-bit word lane = a[3:2].
module ddr3_bridge (
  input  logic        clk_i,
  input  logic        rst_ni,

  input  logic        req_i,
  input  logic [31:0] addr_i,
  input  logic        we_i,
  input  logic [ 3:0] be_i,
  input  logic [31:0] wdata_i,
  output logic        rvalid_o,
  output logic [31:0] rdata_o,

  input  logic         ui_clk,
  input  logic         ui_rst,
  input  logic         init_calib_complete_i,
  output logic [28:0]  app_addr,
  output logic [ 2:0]  app_cmd,
  output logic         app_en,
  input  logic         app_rdy,
  output logic [127:0] app_wdf_data,
  output logic         app_wdf_end,
  output logic [ 15:0] app_wdf_mask,
  output logic         app_wdf_wren,
  input  logic         app_wdf_rdy,
  input  logic [127:0] app_rd_data,
  input  logic         app_rd_data_valid
);

  // ---- clk_i domain: latch the request, toggle req_tog ----
  logic        req_tog;
  logic [28:0] l_addr;
  logic        l_we;
  logic [ 3:0] l_be;
  logic [31:0] l_wdata;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      req_tog <= 1'b0;
      l_addr  <= '0;
      l_we    <= 1'b0;
      l_be    <= '0;
      l_wdata <= '0;
    end else if (req_i) begin
      req_tog <= ~req_tog;
      l_addr  <= addr_i[28:0];
      l_we    <= we_i;
      l_be    <= be_i;
      l_wdata <= wdata_i;
    end
  end

  // ---- ui_clk domain ----
  (* ASYNC_REG = "TRUE" *) logic [2:0] req_sync;
  logic        resp_tog;
  logic [31:0] ui_rdata;
  logic        pend;

  typedef enum logic [2:0] {S_IDLE, S_WR, S_RD_CMD, S_RD_WAIT, S_DONE} state_e;
  state_e st;

  wire req_new = req_sync[2] ^ req_sync[1];
  wire [1:0] lane = l_addr[3:2];

  always_ff @(posedge ui_clk) begin
    if (ui_rst) begin
      req_sync     <= '0;
      st           <= S_IDLE;
      pend         <= 1'b0;
      app_en       <= 1'b0;
      app_wdf_wren <= 1'b0;
      app_wdf_end  <= 1'b0;
      app_cmd      <= 3'd0;
      app_addr     <= '0;
      app_wdf_data <= '0;
      app_wdf_mask <= '1;
      resp_tog     <= 1'b0;
      ui_rdata     <= '0;
    end else begin
      req_sync <= {req_sync[1:0], req_tog};
      if (req_new) pend <= 1'b1;

      case (st)
        S_IDLE: begin
          if ((pend || req_new) && init_calib_complete_i) begin
            pend         <= 1'b0;
            app_addr     <= {1'b0, l_addr[28:4], 3'b000};
            app_en       <= 1'b1;
            if (l_we) begin
              app_cmd      <= 3'd0;
              app_wdf_data <= {4{l_wdata}};
              app_wdf_mask <= ~(16'(l_be) << (4 * lane)); // 1 = byte not written
              app_wdf_wren <= 1'b1;
              app_wdf_end  <= 1'b1;
              st           <= S_WR;
            end else begin
              app_cmd <= 3'd1;
              st      <= S_RD_CMD;
            end
          end
        end

        S_WR: begin
          if (app_en && app_rdy)               app_en       <= 1'b0;
          if (app_wdf_wren && app_wdf_rdy) begin
            app_wdf_wren <= 1'b0;
            app_wdf_end  <= 1'b0;
          end
          if ((!app_en || app_rdy) && (!app_wdf_wren || app_wdf_rdy)) st <= S_DONE;
        end

        S_RD_CMD: begin
          if (app_rdy) begin
            app_en <= 1'b0;
            st     <= S_RD_WAIT;
          end
        end

        S_RD_WAIT: begin
          if (app_rd_data_valid) begin
            ui_rdata <= app_rd_data[32*lane +: 32];
            st       <= S_DONE;
          end
        end

        S_DONE: begin
          resp_tog <= ~resp_tog;
          st       <= S_IDLE;
        end

        default: st <= S_IDLE;
      endcase
    end
  end

  // ---- clk_i domain: response ----
  (* ASYNC_REG = "TRUE" *) logic [2:0] resp_sync;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      resp_sync <= '0;
      rvalid_o  <= 1'b0;
      rdata_o   <= '0;
    end else begin
      resp_sync <= {resp_sync[1:0], resp_tog};
      rvalid_o  <= resp_sync[2] ^ resp_sync[1];
      rdata_o   <= ui_rdata;
    end
  end

endmodule

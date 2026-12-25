// Self-checking test: host -> bus.sv -> {fast RAM, ddr3_bridge -> MIG model}.
// Run: dv/ddr3_bridge/run.sh (needs verilator >= 5.0)
`timescale 1ns/1ps
module tb;
  logic clk = 0, ui_clk = 0, rst_n = 0;
  always #10 clk = ~clk;                 // 50 MHz
  initial begin #3; forever #5 ui_clk = ~ui_clk; end // 100 MHz, other phase

  // host
  logic        h_req [1], h_gnt [1], h_we [1], h_rvalid [1], h_err [1];
  logic [31:0] h_addr [1], h_wdata [1], h_rdata [1];
  logic [ 3:0] h_be [1];
  // devices
  logic        d_req [2], d_we [2], d_rvalid [2], d_err [2];
  logic [31:0] d_addr [2], d_wdata [2], d_rdata [2], base [2], mask [2];
  logic [ 3:0] d_be [2];

  assign base[0] = 32'h00100000; assign mask[0] = 32'hFFFF0000;
  assign base[1] = 32'h40000000; assign mask[1] = 32'hE0000000;
  assign d_err[0] = 0; assign d_err[1] = 0;

  bus #(.NrDevices(2), .NrHosts(1)) u_bus (
    .clk_i(clk), .rst_ni(rst_n),
    .host_req_i(h_req), .host_gnt_o(h_gnt), .host_addr_i(h_addr), .host_we_i(h_we),
    .host_be_i(h_be), .host_wdata_i(h_wdata), .host_rvalid_o(h_rvalid),
    .host_rdata_o(h_rdata), .host_err_o(h_err),
    .device_req_o(d_req), .device_addr_o(d_addr), .device_we_o(d_we), .device_be_o(d_be),
    .device_wdata_o(d_wdata), .device_rvalid_i(d_rvalid), .device_rdata_i(d_rdata),
    .device_err_i(d_err), .cfg_device_addr_base(base), .cfg_device_addr_mask(mask));

  // device 0: 1-cycle RAM
  logic [31:0] fast [256];
  always_ff @(posedge clk) begin
    d_rvalid[0] <= d_req[0];
    if (d_req[0]) begin
      if (d_we[0]) begin
        for (int i = 0; i < 4; i++) if (d_be[0][i]) fast[d_addr[0][9:2]][8*i +: 8] <= d_wdata[0][8*i +: 8];
      end else d_rdata[0] <= fast[d_addr[0][9:2]];
    end
  end

  // device 1: bridge + MIG model
  logic [28:0] app_addr; logic [2:0] app_cmd; logic app_en, app_rdy, app_wdf_rdy;
  logic [127:0] app_wdf_data, app_rd_data; logic app_wdf_end, app_wdf_wren, app_rd_data_valid;
  logic [15:0] app_wdf_mask; logic calib = 0;

  ddr3_bridge u_br (
    .clk_i(clk), .rst_ni(rst_n),
    .req_i(d_req[1]), .addr_i(d_addr[1]), .we_i(d_we[1]), .be_i(d_be[1]), .wdata_i(d_wdata[1]),
    .rvalid_o(d_rvalid[1]), .rdata_o(d_rdata[1]),
    .ui_clk, .ui_rst(!rst_n), .init_calib_complete_i(calib),
    .app_addr, .app_cmd, .app_en, .app_rdy, .app_wdf_data, .app_wdf_end, .app_wdf_mask,
    .app_wdf_wren, .app_wdf_rdy, .app_rd_data, .app_rd_data_valid);

  logic [127:0] mig_mem [bit [24:0]];
  logic [127:0] wq_data; logic [15:0] wq_mask; logic wq_valid;
  logic [28:0] cq_addr; logic cq_valid, cq_wr;
  int rd_cnt; logic [28:0] rd_addr; logic rd_busy;

  always_ff @(posedge ui_clk) begin
    app_rdy     <= ($urandom % 3) != 0;
    app_wdf_rdy <= ($urandom % 3) != 0;
    app_rd_data_valid <= 0;
    // accept write data / commands when rdy was high in the previous cycle (registered rdy)
    if (app_wdf_wren && app_wdf_rdy && !wq_valid) begin wq_data <= app_wdf_data; wq_mask <= app_wdf_mask; wq_valid <= 1; end
    if (app_en && app_rdy && !cq_valid && !(app_cmd == 0 && wq_valid && 0)) begin
      cq_valid <= 1; cq_addr <= app_addr; cq_wr <= (app_cmd == 0);
    end
    if (cq_valid) begin
      if (cq_wr) begin
        if (wq_valid) begin
          logic [127:0] cur;
          cur = mig_mem.exists(cq_addr[27:3]) ? mig_mem[cq_addr[27:3]] : 128'hxxxx;
          for (int b = 0; b < 16; b++) if (!wq_mask[b]) cur[8*b +: 8] = wq_data[8*b +: 8];
          mig_mem[cq_addr[27:3]] = cur;
          wq_valid <= 0; cq_valid <= 0;
        end
      end else if (!rd_busy) begin
        rd_busy <= 1; rd_cnt <= 12; rd_addr <= cq_addr; cq_valid <= 0;
      end
    end
    if (rd_busy) begin
      if (rd_cnt == 0) begin
        app_rd_data <= mig_mem.exists(rd_addr[27:3]) ? mig_mem[rd_addr[27:3]] : 128'hxxxx;
        app_rd_data_valid <= 1; rd_busy <= 0;
      end else rd_cnt <= rd_cnt - 1;
    end
    if (!rst_n) begin wq_valid <= 0; cq_valid <= 0; rd_busy <= 0; end
  end

  // host tasks
  task automatic access(input logic we, input logic [31:0] a, input logic [3:0] be,
                        input logic [31:0] wd, output logic [31:0] rd);
    int t;
    @(negedge clk);
    h_req[0] = 1; h_addr[0] = a; h_we[0] = we; h_be[0] = be; h_wdata[0] = wd;
    do @(posedge clk); while (!h_gnt[0]);
    #1 h_req[0] = 0;
    t = 0;
    while (!h_rvalid[0]) begin @(posedge clk); #1; t++; if (t > 2000) begin $display("TIMEOUT"); $fatal(1); end end
    rd = h_rdata[0];
  endtask

  logic [31:0] ref_mem [int], rd, exp;
  int errors = 0, nacc = 0;

  initial begin
    h_req[0] = 0; h_addr[0] = 0; h_we[0] = 0; h_be[0] = 0; h_wdata[0] = 0;
    #100 rst_n = 1;
    // request while not calibrated: must stall until calib
    fork
      begin access(1, 32'h40000010, 4'hF, 32'hCAFEF00D, rd); end
      begin #3000 calib = 1; end
    join
    // fast device still works with the new bus
    access(1, 32'h00100008, 4'hF, 32'h12345678, rd);
    access(0, 32'h00100008, 4'hF, 0, rd);
    if (rd !== 32'h12345678) begin errors++; $display("FAST RAM mismatch %h", rd); end
    access(0, 32'h40000010, 4'hF, 0, rd);
    if (rd !== 32'hCAFEF00D) begin errors++; $display("first DDR read mismatch %h", rd); end
    ref_mem[32'h10] = 32'hCAFEF00D;

    // random mixed traffic: DDR words in 2 bursts' worth, sub-word writes, interleaved with fast RAM
    for (int n = 0; n < 3000; n++) begin
      logic [31:0] a, off; logic [3:0] be; logic [31:0] wd, mask32;
      off = ($urandom % 64) * 4; // 256 bytes = 16 bursts
      if (n % 7 == 0) off = 32'h1FFFFFC0 + (($urandom % 16) * 4); // top of 512 MiB
      a = 32'h40000000 + off;
      be = $urandom; wd = $urandom;
      if ($urandom % 2) begin
        if (be == 0) be = 4'h1;
        mask32 = {{8{be[3]}}, {8{be[2]}}, {8{be[1]}}, {8{be[0]}}};
        ref_mem[off] = ref_mem.exists(off) ? ((ref_mem[off] & ~mask32) | (wd & mask32)) : (wd & mask32) | 32'hx;
        access(1, a, be, wd, rd);
        if ($urandom % 4 == 0) access(1, 32'h00100000 + ($urandom % 256) * 4, 4'hF, wd, rd);
      end else if (ref_mem.exists(off)) begin
        access(0, a, 4'hF, 0, rd);
        exp = ref_mem[off];
        if (rd !== exp) begin errors++; $display("MISMATCH @%h got %h exp %h", a, rd, exp); end
      end
      nacc++;
    end
    $display("%s: %0d iterations, %0d errors", errors == 0 ? "PASS" : "FAIL", nacc, errors);
    $finish;
  end
endmodule

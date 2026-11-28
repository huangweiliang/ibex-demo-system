// 800x600@60Hz timing generator + 8-colour bar pattern (pixel clock 40 MHz).
// All outputs are registered together so hsync/vsync/de/rgb stay aligned.
module color_bar (
  input  logic       clk,      // pixel clock
  output logic       hsync,
  output logic       vsync,
  output logic       de,       // data enable: high in the visible area
  output logic [7:0] rgb_r,
  output logic [7:0] rgb_g,
  output logic [7:0] rgb_b
);
  // Same timing as the HelloFPGA reference: total 1056 x 628,
  // sync signals are low during the sync pulse.
  localparam int H_ACTIVE = 800, H_FRONT = 40, H_SYNC = 128, H_BACK = 88;
  localparam int V_ACTIVE = 600, V_FRONT = 1,  V_SYNC = 4,   V_BACK = 23;
  localparam int H_TOTAL = H_ACTIVE + H_FRONT + H_SYNC + H_BACK;
  localparam int V_TOTAL = V_ACTIVE + V_FRONT + V_SYNC + V_BACK;

  logic [11:0] h_cnt = '0;
  logic [11:0] v_cnt = '0;

  always_ff @(posedge clk) begin
    if (h_cnt == 12'(H_TOTAL - 1)) begin
      h_cnt <= '0;
      v_cnt <= (v_cnt == 12'(V_TOTAL - 1)) ? 12'd0 : v_cnt + 12'd1;
    end else begin
      h_cnt <= h_cnt + 12'd1;
    end
  end

  // Counter layout per line: SYNC, BACK porch, ACTIVE, FRONT porch.
  localparam int H_START = H_SYNC + H_BACK;
  localparam int V_START = V_SYNC + V_BACK;

  logic active;
  logic [11:0] x;
  assign active = (h_cnt >= 12'(H_START)) && (h_cnt < 12'(H_START + H_ACTIVE)) &&
                  (v_cnt >= 12'(V_START)) && (v_cnt < 12'(V_START + V_ACTIVE));
  assign x = h_cnt - 12'(H_START);

  // 8 vertical bars of 100 pixels: white yellow cyan green magenta red blue black
  logic [2:0]  bar;
  logic [23:0] colour;
  assign bar = 3'(x / 12'(H_ACTIVE / 8));

  always_comb begin
    unique case (bar)
      3'd0:    colour = 24'hFFFFFF;
      3'd1:    colour = 24'hFFFF00;
      3'd2:    colour = 24'h00FFFF;
      3'd3:    colour = 24'h00FF00;
      3'd4:    colour = 24'hFF00FF;
      3'd5:    colour = 24'hFF0000;
      3'd6:    colour = 24'h0000FF;
      default: colour = 24'h000000;
    endcase
  end

  always_ff @(posedge clk) begin
    hsync <= (h_cnt >= 12'(H_SYNC));
    vsync <= (v_cnt >= 12'(V_SYNC));
    de    <= active;
    {rgb_r, rgb_g, rgb_b} <= active ? colour : 24'h000000;
  end
endmodule

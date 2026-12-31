// Integration testbench for udp_echo_top. The TB plays the PC at MII wire level.
// Stimulus and expected replies come from python/gen_top_vectors.py (.mem files).
`timescale 1ns/1ps

module tb_udp_echo_top;

  localparam int N_FRAMES = 76;
  localparam int MAX_B    = 32768;

  logic        rx_clk = 0, tx_clk = 0, rst_n = 0;
  logic        rx_dv = 0, rx_er = 0;
  logic [3:0]  rxd = 0;
  logic [3:0]  txd;
  logic        tx_en, busy;
  logic [15:0] echo_cnt, drop_cnt;

  udp_echo_top dut (.*);

  always #20 rx_clk = ~rx_clk;                       // 25 MHz
  initial begin #7; forever #20.003 tx_clk = ~tx_clk; end  // 25 MHz - 150 ppm, phase shifted

  logic [7:0]  req  [0:MAX_B-1];
  logic [7:0]  rsp  [0:MAX_B-1];
  logic [63:0] info [0:N_FRAMES-1];                  // {req_len, rsp_len, burst, 0}
  int n_err = 0;

  // ---------------- PHY receive side: check replies ----------------
  int  rsp_frame = 0, rsp_base = 0, nib_i = 0, n_got = 0, gap = 1000, k, exp_len;
  bit  tx_en_d = 0, bad;
  logic [3:0] lo;
  realtime t_rx_end = 0;
  int  lat;

  task automatic skip_silent();
    while (rsp_frame < N_FRAMES && info[rsp_frame][47:32] == 0) rsp_frame++;
  endtask

  always @(posedge tx_clk) if (rst_n) begin
    if (tx_en) begin
      if (!tx_en_d) begin                            // reply starts
        skip_silent();
        nib_i = 0; bad = 0;
        if (gap < 24) begin $error("IFG only %0d nibbles", gap); n_err++; end
        if (rsp_frame == N_FRAMES) begin $error("[%0t] unexpected reply", $time); n_err++; end
        exp_len = (rsp_frame < N_FRAMES) ? info[rsp_frame][47:32] : 0;
        if (n_got == 0) begin
          lat = int'(($realtime - t_rx_end) / 40.0);
          $display("  first reply: tx_en rises about %0d clocks after the last request nibble", lat);
        end
      end
      if (nib_i < 16) begin
        if (txd !== ((nib_i == 15) ? 4'hD : 4'h5) && !bad) begin
          $error("reply %0d: bad preamble nibble %0d = %h", n_got, nib_i, txd); n_err++; bad = 1;
        end
      end else if (nib_i % 2 == 0) lo = txd;
      else begin
        k = (nib_i - 16) / 2;
        if (k < exp_len && {txd, lo} !== rsp[rsp_base + k] && !bad) begin
          $error("reply %0d (request %0d) byte %0d: got %h expected %h",
                 n_got, rsp_frame, k, {txd, lo}, rsp[rsp_base + k]); n_err++; bad = 1;
        end
      end
      nib_i++; gap = 0;
    end else begin
      if (tx_en_d) begin                             // reply ended
        if (nib_i != 16 + 2*exp_len) begin
          $error("reply %0d: %0d nibbles, expected %0d", n_got, nib_i, 16 + 2*exp_len); n_err++;
        end
        rsp_base += exp_len; rsp_frame++; n_got++;
      end
      gap++;
    end
    tx_en_d = tx_en;
  end

  // ---------------- PHY transmit side: send requests ----------------
  task automatic nib(logic [3:0] v, logic dv);
    @(negedge rx_clk); rxd <= v; rx_dv <= dv;
  endtask

  int base = 0, n_exp = 0, len;
  logic [7:0] b;
  initial begin
    $readmemh("req_bytes.mem", req);
    $readmemh("rsp_bytes.mem", rsp);
    $readmemh("frame_info.mem", info);
    if ($isunknown(info[N_FRAMES-1])) begin
      $display("*** FAIL: .mem files not found ***"); $finish;
    end
    repeat (5) @(negedge rx_clk); rst_n = 1;
    repeat (10) @(negedge rx_clk);

    for (int f = 0; f < N_FRAMES; f++) begin
      len = info[f][63:48];
      if (info[f][47:32] != 0) n_exp++;
      repeat (15) nib(4'h5, 1);
      nib(4'hD, 1);
      for (int i = 0; i < len; i++) begin
        b = req[base + i];
        nib(b[3:0], 1); nib(b[7:4], 1);
      end
      if (f == 0) t_rx_end = $realtime;
      base += len;
      repeat (24) nib(4'h0, 0);                      // minimum gap: 12 bytes
      if (info[f][31:16] == 0) repeat (2*len + 300) nib(4'h0, 0);  // let the reply finish
    end
    repeat (2000) @(negedge rx_clk);

    if (n_got != n_exp)       begin $error("got %0d replies, expected %0d", n_got, n_exp); n_err++; end
    if (echo_cnt !== n_exp)   begin $error("echo_cnt=%0d expected %0d", echo_cnt, n_exp); n_err++; end
    if (drop_cnt !== 0)       begin $error("drop_cnt=%0d expected 0", drop_cnt); n_err++; end
    $display("requests=%0d  replies expected=%0d got=%0d  errors=%0d", N_FRAMES, n_exp, n_got, n_err);
    if (n_err == 0) $display("*** PASS ***"); else $display("*** FAIL ***");
    $finish;
  end

  initial begin #100ms; $display("*** FAIL: timeout ***"); $finish; end
endmodule

// Self-checking random testbench for async_fifo
// Clock periods (ns) can be overridden: -DWPERIOD=40 -DRPERIOD=10
`timescale 1ns/1ps

`ifndef WPERIOD
  `define WPERIOD 40   // 25 MHz  (PHY side)
`endif
`ifndef RPERIOD
  `define RPERIOD 10   // 100 MHz (system side)
`endif
`ifndef SEED
  `define SEED 1
`endif

module tb_async_fifo;

  localparam int DATA_W = 9;
  localparam int ADDR_W = 4;
  localparam int DEPTH  = 1 << ADDR_W;
  localparam int N_RAND = 5000;

  logic              wclk = 0, rclk = 0;
  logic              wrst_n = 0, rrst_n = 0;
  logic              winc = 0, rinc = 0;
  logic [DATA_W-1:0] wdata = '0;
  logic [DATA_W-1:0] rdata;
  logic              wfull, rempty;

  async_fifo #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) dut (.*);

  always #(`WPERIOD/2.0) wclk = ~wclk;
  always #(`RPERIOD/2.0) rclk = ~rclk;

  // ---------------- Scoreboard ----------------
  logic [DATA_W-1:0] model_q [$];
  int n_wr = 0, n_rd = 0, n_err = 0;
  int n_full_cyc = 0, n_empty_cyc = 0, n_wr_blocked = 0, n_rd_blocked = 0;
  int wprob = 50, rprob = 50;   // % chance to assert winc / rinc

  // Write monitor: a write happens on posedge wclk when winc && !wfull
  always @(posedge wclk) if (wrst_n) begin
    if (wfull) n_full_cyc++;
    if (winc && wfull) n_wr_blocked++;
    if (winc && !wfull) begin
      model_q.push_back(wdata);
      n_wr++;
      if (model_q.size() > DEPTH) begin
        $error("[%0t] OVERFLOW: wfull=0 but model holds %0d > %0d words",
               $time, model_q.size(), DEPTH);
        n_err++;
      end
    end
  end

  // Read monitor: a read happens on posedge rclk when rinc && !rempty
  logic [DATA_W-1:0] exp;
  always @(posedge rclk) if (rrst_n) begin
    if (rempty) n_empty_cyc++;
    if (rinc && rempty) n_rd_blocked++;
    if (rinc && !rempty) begin
      if (model_q.size() == 0) begin
        $error("[%0t] UNDERFLOW: rempty=0 but model is empty", $time);
        n_err++;
      end else begin
        exp = model_q.pop_front();
        n_rd++;
        if (rdata !== exp) begin
          $error("[%0t] DATA MISMATCH: got %h, expected %h", $time, rdata, exp);
          n_err++;
        end
      end
    end
  end

  // ---------------- Drivers ----------------
  bit stop_wr = 1, stop_rd = 1;

  always @(posedge wclk) begin
    #1;
    if (!stop_wr) begin
      winc  <= ($urandom_range(99) < wprob);
      wdata <= $urandom;
    end else winc <= 0;
  end

  always @(posedge rclk) begin
    #1;
    if (!stop_rd) rinc <= ($urandom_range(99) < rprob);
    else          rinc <= 0;
  end

  task automatic wait_w(int n); repeat (n) @(posedge wclk); endtask
  task automatic wait_r(int n); repeat (n) @(posedge rclk); endtask

  task automatic check(bit cond, string msg);
    if (!cond) begin $error("[%0t] CHECK FAILED: %s", $time, msg); n_err++; end
  endtask

  // ---------------- Test sequence ----------------
  int seed = `SEED;
  initial begin
`ifdef __ICARUS__
    void'($urandom(seed));      // Icarus: seed via -DSEED=n
`endif
    // Vivado xsim: seed via simulator option  -sv_seed n
    $display("=== async_fifo TB: wclk=%0dns rclk=%0dns seed=%0d ===",
             `WPERIOD, `RPERIOD, `SEED);

    // T0: reset values (check DURING reset, before any clock can fix them)
    wait_w(3);
    check(rempty === 1'b1, "rempty must be 1 while in reset");
    check(wfull  === 1'b0, "wfull must be 0 while in reset");
    wrst_n = 1; rrst_n = 1;
    wait_w(2);
    check(rempty === 1'b1, "rempty must be 1 after reset");
    check(wfull  === 1'b0, "wfull must be 0 after reset");

    // T1: fill until full (reads off), extra writes must be ignored
    wprob = 100; stop_wr = 0;
    while (wfull !== 1'b1) @(posedge wclk);
    wait_w(5);                          // keep pushing while full
    stop_wr = 1; wait_w(2);
    check(model_q.size() == DEPTH,
          $sformatf("fill: expected %0d words, model has %0d", DEPTH, model_q.size()));
    check(wfull === 1'b1, "wfull must stay high (level, not pulse)");

    // T2: drain until empty (writes off), extra reads must be ignored
    rprob = 100; stop_rd = 0;
    while (rempty !== 1'b1) @(posedge rclk);
    wait_r(5);
    stop_rd = 1; wait_r(2);
    check(model_q.size() == 0, "drain: model should be empty");
    check(rempty === 1'b1, "rempty must stay high (level, not pulse)");
    wait_w(4);
    check(wfull === 1'b0, "wfull must clear after drain");

    // T3: random traffic, three moods
    $display("T3a balanced");     wprob = 50; rprob = 50; stop_wr = 0; stop_rd = 0;
    while (n_wr < N_RAND/3) @(posedge wclk);
    $display("T3b writer-heavy"); wprob = 90; rprob = 20;
    while (n_wr < 2*N_RAND/3) @(posedge wclk);
    $display("T3c reader-heavy"); wprob = 20; rprob = 90;
    while (n_wr < N_RAND) @(posedge wclk);

    // T4: stop writing, drain the rest
    stop_wr = 1; rprob = 100;
    $display("T4 drain");
    while (!(rempty === 1'b1 && model_q.size() == 0)) @(posedge rclk);
    wait_r(10);
    stop_rd = 1;

    // ---------------- Report ----------------
    $display("writes=%0d reads=%0d left_in_model=%0d", n_wr, n_rd, model_q.size());
    $display("coverage: full_cycles=%0d empty_cycles=%0d blocked_wr=%0d blocked_rd=%0d",
             n_full_cyc, n_empty_cyc, n_wr_blocked, n_rd_blocked);
    check(n_wr == n_rd, "every written word must be read");
    check(n_full_cyc > 0 && n_empty_cyc > 0, "both full and empty must be hit");
    if (n_err == 0) $display("*** PASS ***");
    else            $display("*** FAIL: %0d errors ***", n_err);
    $finish;
  end

  // Watchdog
  initial begin
    #20ms;
    $error("TIMEOUT");
    $display("  n_wr=%0d n_rd=%0d model=%0d wfull=%b rempty=%b stop_wr=%b stop_rd=%b",
             n_wr, n_rd, model_q.size(), wfull, rempty, stop_wr, stop_rd);
    $display("*** FAIL: timeout ***"); $finish;
  end

  // ---------------- SVA (Vivado xsim / Questa; Icarus skips this) ----------------
`ifndef __ICARUS__
  // No write is accepted while full
  a_no_wr_when_full: assert property (@(posedge wclk) disable iff (!wrst_n)
    (winc && wfull) |=> ($stable(dut.wbin)))
    else $error("SVA: write pointer moved while full");

  // No read is accepted while empty
  a_no_rd_when_empty: assert property (@(posedge rclk) disable iff (!rrst_n)
    (rinc && rempty) |=> ($stable(dut.rbin)))
    else $error("SVA: read pointer moved while empty");

  // Gray pointers change at most one bit per clock (the whole point of Gray)
  a_wgray_onehot: assert property (@(posedge wclk) disable iff (!wrst_n)
    $countones(dut.wgray ^ $past(dut.wgray)) <= 1);
  a_rgray_onehot: assert property (@(posedge rclk) disable iff (!rrst_n)
    $countones(dut.rgray ^ $past(dut.rgray)) <= 1);

  // Coverage: we actually hit full and empty
  c_full:  cover property (@(posedge wclk) $rose(wfull));
  c_empty: cover property (@(posedge rclk) $rose(rempty));
`endif

endmodule
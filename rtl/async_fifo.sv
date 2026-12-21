module async_fifo#(
parameter int DATA_W = 9,   
parameter int ADDR_W = 4  
)(
input  logic wclk, wrst_n, winc,
input  logic [DATA_W-1:0] wdata,
output logic wfull,

input  logic rclk, rrst_n, rinc,
output logic [DATA_W-1:0] rdata,
output logic rempty
);

logic [DATA_W-1:0] mem [0:(1<<ADDR_W)-1];

// pointer rộng ADDR_W+1 bit (bit thừa để phân biệt full/empty)
logic [ADDR_W:0] wbin, wbin_n, wgray, wgray_n;
logic [ADDR_W:0] rbin, rbin_n, rgray, rgray_n;
logic [ADDR_W:0] rgray_w1, rgray_w2;  // rptr sang wclk
logic [ADDR_W:0] wgray_r1, wgray_r2;  // wptr sang rclk
logic wfull_n, rempty_n;

// ---------- Write domain ----------
assign wbin_n = wbin + (winc & ~wfull);
assign wgray_n = (wbin_n >> 1) ^ wbin_n;
// full: 2 bit trên khác nhau, phần còn lại giống
assign wfull_n = (wgray_n == {~rgray_w2[ADDR_W:ADDR_W-1], rgray_w2[ADDR_W-2:0]});

always_ff @(posedge wclk or negedge wrst_n) begin
    if (!wrst_n) {wbin, wgray, wfull} <= '0;
    else {wbin, wgray, wfull} <= {wbin_n, wgray_n, wfull_n};
end

always_ff @(posedge wclk)
    if (winc && !wfull) mem[wbin[ADDR_W-1:0]] <= wdata;

always_ff @(posedge wclk or negedge wrst_n) begin
    if (!wrst_n) {rgray_w2, rgray_w1} <= '0;
    else {rgray_w2, rgray_w1} <= {rgray_w1, rgray};
end

// ---------- Read domain ----------
assign rbin_n = rbin + (rinc & ~rempty);
assign rgray_n = (rbin_n >> 1) ^ rbin_n;
assign rempty_n = (rgray_n == wgray_r2);

always_ff @(posedge rclk or negedge rrst_n) begin
    if (!rrst_n) {rbin, rgray} <= '0;
    else {rbin, rgray} <= {rbin_n, rgray_n};
end

always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) rempty <= 1'b1;          // reset xong là empty
    else rempty <= rempty_n;

always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) {wgray_r2, wgray_r1} <= '0;
    else {wgray_r2, wgray_r1} <= {wgray_r1, wgray};

assign rdata = mem[rbin[ADDR_W-1:0]];

endmodule

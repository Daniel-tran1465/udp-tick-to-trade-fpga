module udp_echo#(
parameter logic [47:0] MY_MAC = 48'h02_00_00_00_AA_01,
parameter logic [31:0] MY_IP = 32'hC0_A8_01_32,
parameter logic [15:0] MY_PORT = 16'd6000,
parameter int MAX_PAY = 1472
)(
input logic clk,
input logic rst_n,
input logic [7:0] p_data,
input logic p_valid,
input logic p_sof,
input logic [47:0] src_mac,
input logic [31:0] src_ip,
input logic [15:0] src_port,
input logic [15:0] udp_len,
input logic f_done,
input logic f_ok,
input logic fifo_wfull,
output logic [8:0] fifo_wdata,
output logic fifo_winc,
output logic busy,
output logic [15:0] echo_cnt,
output logic [15:0] drop_cnt
);

typedef enum logic {IDLE, SEND} st;
st curr_st, nxt_st;

logic [7:0] pay_mem [MAX_PAY];
logic [10:0] pay_cnt;
logic [10:0] wa;
logic [47:0] r_mac;
logic [31:0] r_ip;
logic [15:0] r_port;
logic [15:0] r_ulen;
logic [15:0] r_csum;
logic accept;
logic [10:0] j;
logic [15:0] n_total;
logic [7:0] hdr_byte;
logic [7:0] cur_byte;

logic [15:0] pay_len_q;
logic len_ok;

logic [15:0] tl;
logic [15:0] tl_r;
logic [15:0] tl_q;
logic [19:0] s;
logic [19:0] s_q;
logic [16:0] f1;
logic [15:0] fold;
logic [15:0] csum_calc;

assign accept = f_done && f_ok && (curr_st == IDLE) && len_ok;
assign fifo_winc = (curr_st == SEND) && !fifo_wfull;
assign fifo_wdata = {(j == (n_total-1)), cur_byte};
assign busy = (curr_st == SEND);
assign wa = p_sof ? 0 : pay_cnt;
assign n_total = 34 + r_ulen;
assign cur_byte = (j < 42) ? hdr_byte : pay_mem[j-42];

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        tl_q <= 0;
        s_q <= 0;
        pay_len_q <= 0;
        len_ok <= 0;
    end else begin
        tl_q <= tl;
        s_q <= s;
        pay_len_q <= udp_len - 16'd8;
        len_ok <= (pay_cnt == pay_len_q);
    end
end

assign tl = udp_len + 16'd20;
assign tl_r = r_ulen + 16'd20;
assign s = 20'h4500 + tl_q + 20'h0000 + 20'h4000 + 20'h4011 + MY_IP[31:16] + MY_IP[15:0] + src_ip[31:16] + src_ip[15:0];
assign f1 = s_q[15:0] + s_q[19:16];
assign fold = f1[15:0] + f1[16];
assign csum_calc = ~fold;

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        curr_st <= IDLE;
    end else begin
        curr_st <= nxt_st;
    end
end

always_comb begin
    nxt_st = curr_st;
    case(curr_st)
        IDLE: begin
                if(accept) nxt_st = SEND;
              end
        SEND: begin
                if(fifo_winc && (j == (n_total-1))) nxt_st = IDLE;
              end
        default: nxt_st = IDLE;
    endcase
end

always_comb begin
    case(j)
      // ---- Ethernet: destination MAC = sender's MAC ----
        0:  hdr_byte = r_mac[47:40];
        1:  hdr_byte = r_mac[39:32];
        2:  hdr_byte = r_mac[31:24];
        3:  hdr_byte = r_mac[23:16];
        4:  hdr_byte = r_mac[15:8];
        5:  hdr_byte = r_mac[7:0];
       // ---- Ethernet: source MAC = FPGA's MAC ----
        6:  hdr_byte = MY_MAC[47:40];
        7:  hdr_byte = MY_MAC[39:32];
        8:  hdr_byte = MY_MAC[31:24];
        9:  hdr_byte = MY_MAC[23:16];
        10: hdr_byte = MY_MAC[15:8];
        11: hdr_byte = MY_MAC[7:0];
        // ---- EtherType IPv4 ----
        12: hdr_byte = 8'h08;
        13: hdr_byte = 8'h00;
        // ---- IPv4 header ----
        14: hdr_byte = 8'h45;            // version 4, IHL 5 (20 byte)
        15: hdr_byte = 8'h00;            // TOS
        16: hdr_byte = tl_r[15:8];       // total length
        17: hdr_byte = tl_r[7:0];
        18: hdr_byte = 8'h00;            // identification
        19: hdr_byte = 8'h00;
        20: hdr_byte = 8'h40;            // flags: DF (don't fragment)
        21: hdr_byte = 8'h00;            // fragment offset
        22: hdr_byte = 8'h40;            // TTL = 64
        23: hdr_byte = 8'h11;            // protocol = UDP
        24: hdr_byte = r_csum[15:8];     // IP header checksum
        25: hdr_byte = r_csum[7:0];
        26: hdr_byte = MY_IP[31:24];     // source IP = FPGA's IP
        27: hdr_byte = MY_IP[23:16];
        28: hdr_byte = MY_IP[15:8];
        29: hdr_byte = MY_IP[7:0];
        30: hdr_byte = r_ip[31:24];      // destination IP = sender's IP
        31: hdr_byte = r_ip[23:16];
        32: hdr_byte = r_ip[15:8];
        33: hdr_byte = r_ip[7:0];
        // ---- UDP header ----
        34: hdr_byte = MY_PORT[15:8];    // source port = FPGA's port
        35: hdr_byte = MY_PORT[7:0];
        36: hdr_byte = r_port[15:8];     // destination port = sender's port
        37: hdr_byte = r_port[7:0];
        38: hdr_byte = r_ulen[15:8];     // UDP length (unchanged)
        39: hdr_byte = r_ulen[7:0];
        // 40-41: UDP checksum = 0 (unused); j >= 42 also lands here,
        // but cur_byte takes those bytes from pay_mem instead
        default: hdr_byte = 8'h00;  
    endcase
end


always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        pay_cnt <= '0;
    end else if (p_valid && (curr_st == IDLE)) begin
        pay_cnt <= wa + 1;
    end else if (f_done) begin
        pay_cnt <= '0;
    end
end

always_ff @(posedge clk) begin
    if (p_valid && (curr_st == IDLE)) begin
        pay_mem[wa] <= p_data;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        drop_cnt <= '0;
        j <= '0;
        echo_cnt <= '0;
        r_mac <= '0;
        r_ip <= '0;
        r_port <= '0;
        r_ulen <= '0;
        r_csum <= '0;
    end else begin
        if ((curr_st == IDLE) && accept) begin
            r_mac <= src_mac;
            r_ip <= src_ip;
            r_port <= src_port;
            r_ulen <= udp_len;
            r_csum <= csum_calc;
            j <= 0;
        end else if ((curr_st == SEND) && fifo_winc) begin
            j <= j + 1;
            if (j == (n_total-1)) echo_cnt <= echo_cnt + 1;
        end
        if (f_done && f_ok && !accept) begin
            drop_cnt <= drop_cnt + 1;
        end
    end
end

endmodule

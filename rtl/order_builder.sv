module order_builder #(
parameter logic [47:0] MY_MAC = 48'h02_00_00_00_AA_01,
parameter logic [31:0] MY_IP = 32'hC0_A8_01_32,
parameter logic [15:0] MY_PORT = 16'd6000
)(
input logic clk,
input logic rst_n,
input logic fire,
input logic [31:0] price,
input logic [47:0] src_mac,
input logic [31:0] src_ip,
input logic [15:0] src_port,
input logic fifo_wfull,
output logic [8:0] fifo_wdata,
output logic fifo_winc,
output logic busy,
output logic [15:0] order_cnt,
output logic [15:0] drop_cnt
);

localparam int N_TOTAL = 50; 
localparam logic [19:0] CSUM_BASE = 20'h4500 + 20'h0024 + 20'h4000 + 20'h4011 + MY_IP[31:16] + MY_IP[15:0];

typedef enum logic {IDLE, SEND} st;
st curr_st, nxt_st;

logic [47:0] r_mac;
logic [31:0] r_ip;
logic [15:0] r_port;
logic [31:0] r_price;
logic [15:0] r_csum;
logic [5:0] j;
logic [7:0] cur_byte;
logic [19:0] s;
logic [16:0] f1;
logic [15:0] fold;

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
                if(fire) nxt_st = SEND;
              end
        SEND: begin
                if(fifo_winc && (j == 49)) nxt_st = IDLE;
              end
        default: nxt_st = IDLE;
    endcase
end

assign busy = (curr_st == SEND);
assign fifo_winc = (curr_st == SEND) && !fifo_wfull;
assign fifo_wdata = {j==49, cur_byte};

assign s = CSUM_BASE + r_ip[31:16] + r_ip[15:0];
assign f1 = s[15:0] + s[19:16];
assign fold = f1[15:0] + f1[16];

always_comb begin
    case(j)
        // ---- Ethernet: destination MAC = sender's MAC ----
        0:  cur_byte = r_mac[47:40];
        1:  cur_byte = r_mac[39:32];
        2:  cur_byte = r_mac[31:24];
        3:  cur_byte = r_mac[23:16];
        4:  cur_byte = r_mac[15:8];
        5:  cur_byte = r_mac[7:0];
       // ---- Ethernet: source MAC = FPGA's MAC ----
        6:  cur_byte = MY_MAC[47:40];
        7:  cur_byte = MY_MAC[39:32];
        8:  cur_byte = MY_MAC[31:24];
        9:  cur_byte = MY_MAC[23:16];
        10: cur_byte = MY_MAC[15:8];
        11: cur_byte = MY_MAC[7:0];
        // ---- EtherType IPv4 ----
        12: cur_byte = 8'h08;
        13: cur_byte = 8'h00;
        // ---- IPv4 header ----
        14: cur_byte = 8'h45;            // version 4, IHL 5 (20 byte)
        15: cur_byte = 8'h00; 
        16: cur_byte = 8'h00;
        17: cur_byte = 8'h24;
        18: cur_byte = 8'h00;            // identification
        19: cur_byte = 8'h00;
        20: cur_byte = 8'h40;            // flags: DF (don't fragment)
        21: cur_byte = 8'h00;            // fragment offset
        22: cur_byte = 8'h40;            // TTL = 64
        23: cur_byte = 8'h11;            // protocol = UDP
        24: cur_byte = r_csum[15:8]; 
        25: cur_byte = r_csum[7:0];
        26: cur_byte = MY_IP[31:24];     // source IP = FPGA's IP
        27: cur_byte = MY_IP[23:16];
        28: cur_byte = MY_IP[15:8];
        29: cur_byte = MY_IP[7:0];
        30: cur_byte = r_ip[31:24];      // destination IP = sender's IP
        31: cur_byte = r_ip[23:16];
        32: cur_byte = r_ip[15:8];
        33: cur_byte = r_ip[7:0];
        // ---- UDP header ----
        34: cur_byte = MY_PORT[15:8];    // source port = FPGA's port
        35: cur_byte = MY_PORT[7:0];
        36: cur_byte = r_port[15:8];     // destination port = sender's port
        37: cur_byte = r_port[7:0];
        38: cur_byte = 8'h00;
        39: cur_byte = 8'h10;
        40, 41: cur_byte = 8'h00;
        42: cur_byte = "B";
        43: cur_byte = "U";
        44: cur_byte = "Y";
        45: cur_byte = ":";
        46: cur_byte = r_price[31:24];
        47: cur_byte = r_price[23:16];
        48: cur_byte = r_price[15:8];
        49: cur_byte = r_price[7:0];
        default: cur_byte = 8'h00;
    endcase
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        r_csum <= 0;
    end else begin
        r_csum <= ~fold;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        j <= 0;
        r_mac <= 0;
        r_ip <= 0;
        r_port <= 0;
        r_price <= 0;
        order_cnt <= 0;
        drop_cnt <= 0;
    end else begin
        if((curr_st == IDLE) && fire) begin
            j <= 0;
            r_mac <= src_mac;
            r_ip <= src_ip;
            r_port <= src_port;
            r_price <= price;
        end
        if(curr_st == SEND) begin
            if(fifo_winc) begin
                j <= j + 1;
                if(j == 49) order_cnt <= order_cnt + 1;
            end
            if(fire) begin
                drop_cnt <= drop_cnt + 1;
            end
        end
    end
end

endmodule

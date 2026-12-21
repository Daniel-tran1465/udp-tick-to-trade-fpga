module mac_rx_mii #(
parameter int NIB_PRE = 4'h5,
parameter int NIB_SFD = 4'hD,
parameter int MIN_LEN = 64,
parameter int MAX_LEN = 1518
)(
input logic rx_clk,
input logic rst_n,
input logic rx_dv,
input logic [3:0] rxd,
input logic rx_er,
output logic [7:0] m_data,
output logic m_valid,
output logic m_sof,
output logic m_eof,
output logic m_good
);

logic [3:0] rxd_q;
logic rx_dv_q, rx_er_q;
logic phase;
logic [3:0] nib_lo;
logic byte_stb;
logic [7:0] byte_now;
logic [10:0] byte_cnt;
logic err;
logic crc_ok;

typedef enum logic [1:0] {IDLE, PREAMBLE, DATA, DROP} state;
state curr_st, nxt_st;

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(rst_n) begin
        rxd_q <= '0;
        rx_dv_q <= '0;
        rx_er_q <= '0;
    end else begin
        rxd_q <= rxd;
        rx_dv_q <= rx_dv;
        rx_er_q <= rx_er;
    end
end

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(rst_n) begin
        curr_st <= IDLE;
    end else begin
        curr_st <= nxt_st;
    end
end

always_comb begin
    nxt_st = curr_st;
    case(curr_st)
        IDLE: begin
        
              end
        PREAMBLE: begin
        
                  end
        DATA: begin
        
              end
        DROP: begin
        
              end
    endcase
end

endmodule

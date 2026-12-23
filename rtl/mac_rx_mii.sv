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

assign byte_now = {rxd_q, nib_lo};

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(!rst_n) begin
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
    if(!rst_n) begin
        curr_st <= IDLE;
    end else begin
        curr_st <= nxt_st;
    end
end

always_comb begin
    nxt_st = curr_st;
    m_valid = '0;
    m_sof = '0;
    m_eof = '0;
    byte_stb = '0;
    m_data = '0;
    m_good = '0;
    case(curr_st)
        IDLE: begin
                 if(rx_dv_q == 1) begin
                     if(rxd_q == NIB_PRE) begin
                        nxt_st = PREAMBLE;
                     end else begin
                        nxt_st = DROP;
                     end
                 end
              end
        PREAMBLE: begin
                     if(rxd_q == NIB_SFD) begin
                        nxt_st = DATA;
                     end else if (rxd_q != NIB_PRE) begin
                        nxt_st = DROP;
                     end else begin
                        nxt_st = PREAMBLE;
                     end
                     if(rx_dv_q == 0) nxt_st = IDLE;
                  end
        DATA: begin
                 if(phase == '1) begin
                    byte_stb = rx_dv_q;
                    m_data = byte_now;
                    m_valid = byte_stb;
                    if(byte_cnt == '0) m_sof = byte_stb;
                 end
                 if(rx_dv_q == '0) begin
                    m_eof = 1;
                    m_good = crc_ok && !err && (phase == '0) && (((byte_cnt > MIN_LEN) || (byte_cnt == MIN_LEN)) && ((byte_cnt < MAX_LEN) || (byte_cnt == MAX_LEN)));
                    nxt_st = IDLE;
                 end
              end
        DROP: begin
                 if(rx_dv_q == '0) nxt_st = IDLE;
              end
        default: nxt_st = IDLE;
    endcase
end

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(!rst_n) begin
        phase <= '0;
        byte_cnt <= '0;
    end else if ((curr_st == DATA) && rx_dv_q) begin
        if (phase == '0) begin
            phase <= '1;
        end else begin
            phase <= '0;
            if(byte_cnt < 11'h7FF) byte_cnt <= byte_cnt + 1;
        end
    end else if ((curr_st != DATA) && (nxt_st == DATA)) begin
        phase <= '0;
        byte_cnt <= '0;
    end
end

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(!rst_n) begin
        err <= '0;
    end else if ((curr_st != DATA) && (nxt_st == DATA)) begin
        err <= '0;
    end else if (rx_er_q == '1) begin
        err <= '1;
    end
end

always_ff @(posedge rx_clk or negedge rst_n) begin
    if(!rst_n) begin
        nib_lo <= '0;
    end else if((curr_st == DATA) && (phase == '0)) begin
        nib_lo <= rxd_q;
    end
end

crc32_eth crc32_eth_inst(
.clk(rx_clk),
.rst(!rst_n),
.sof(byte_stb && (byte_cnt == '0)),
.data(byte_now),
.en(byte_stb),
.crc_reg(),
.fcs(),
.crc_ok(crc_ok)
 );

endmodule

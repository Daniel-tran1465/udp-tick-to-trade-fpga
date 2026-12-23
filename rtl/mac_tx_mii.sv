module mac_tx_mii#(
parameter int NIB_PRE = 4'h5,
parameter int NIB_SFD = 4'hD,
parameter int PRE_NIBS = 15,
parameter int MIN_DATA = 60,
parameter int IFG_NIB = 24
)(
input logic tx_clk,
input logic rst_n,
input logic [7:0] s_data,
input logic s_valid,
input logic s_last,
output logic s_ready,
output logic [3:0] txd,
output logic tx_en
);

typedef enum logic [2:0] {IDLE, PRE, DATA, PAD, FCS, IFG} st;
st curr_st, nxt_st;

logic [4:0] cnt;
logic phase;
logic [7:0] cur_byte;
logic cur_last;
logic [10:0] byte_cnt;
logic take;
logic pad_take;
logic [31:0] fcs;

assign s_ready = ((curr_st == PRE) && (cnt == PRE_NIBS)) || ((curr_st == DATA) && (phase == 1) && !cur_last);
assign take = s_valid && s_ready;
assign pad_take = (phase == 1) && (((curr_st == DATA) && cur_last) || curr_st == PAD) && byte_cnt < MIN_DATA;

always_ff @(posedge tx_clk or negedge rst_n) begin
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
                 if(s_valid == 1) nxt_st = PRE;
              end
        PRE: begin
                if(take) nxt_st = DATA;
             end
        DATA: begin
                 if(phase == 0) begin
                    nxt_st = DATA;
                 end else if(phase == 1) begin
                     if(take) begin
                        nxt_st = DATA;
                     end else if(pad_take) begin
                        nxt_st = PAD;
                     end else begin
                        nxt_st = FCS;
                     end
                 end
              end 
        PAD: begin
                if(phase == 0) begin
                    nxt_st = PAD;
                 end else if(phase == 1) begin
                     if(take) begin
                        nxt_st = DATA;
                     end else if(pad_take) begin
                        nxt_st = PAD;
                     end else begin
                        nxt_st = FCS;
                     end
                 end
             end 
        FCS: begin
                if(cnt == 7) nxt_st = IFG;
             end 
        IFG: begin
                if(cnt == 23) nxt_st = IDLE;
             end
        default: nxt_st = IDLE;
    endcase
end

crc32_eth crc32_eth_inst(
.clk(tx_clk),
.rst(!rst_n),
.sof(take && (curr_st == PRE)),
.data(take ? s_data : 8'h00),
.en(take || pad_take),
.crc_reg(),
.fcs(fcs),
.crc_ok()
 );
 
 always_ff @(posedge tx_clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_en <= '0;
        txd <= '0;
        cnt <= '0;
        cur_byte <= '0;
        cur_last <= '0;
        byte_cnt <= '0;
        phase <= '0;
    end else if(curr_st == IDLE) begin
        tx_en <= '0;
        if(s_valid == 1) cnt <= '0;
    end else if(curr_st == PRE) begin
        tx_en <= '1;
        txd <= 5;
        cnt <= cnt + 1;
        if(cnt == 15) begin
            txd <= NIB_SFD;
            if(take) begin
                cur_byte <= s_data;
                cur_last <= s_last;
                byte_cnt <= 1;
                phase <= '0;
            end
        end
    end else if((curr_st == DATA) || (curr_st == PAD)) begin
        if(phase == '0) begin
            txd <= cur_byte[3:0];
            phase <= '1;
        end else begin
            txd <= cur_byte[7:4];
            phase <= '0;
        end
        
        if(take) begin
            cur_byte <= s_data;
            cur_last <= s_last;
            byte_cnt <= byte_cnt + 1;
        end else if(pad_take) begin
            cur_byte <= '0;
            byte_cnt <= byte_cnt + 1;
        end else begin
            cnt <= '0;
        end
    end else if(curr_st == FCS) begin
        tx_en <= '1;
        txd <= fcs[4*cnt +: 4];
        cnt <= cnt + 1;
        if(cnt == 7) cnt <= '0;
    end else if(curr_st == IFG) begin
        tx_en <= '0;
        cnt <= cnt + 1;
    end
 end

endmodule

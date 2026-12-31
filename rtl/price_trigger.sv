module price_trigger(
input logic clk,
input logic rst_n,
input logic [7:0] p_data,
input logic p_valid,
input logic p_sof,
input logic p_last,
input logic f_done,
input logic f_ok,
input logic [31:0] thresh,
output logic [31:0] price,
output logic hit,
output logic fire,
output logic cancel
);

logic [3:0] pos, k;
logic [31:0] acc, acc_next;
logic char_bad, bad, bad_now, pend;

assign k = p_sof ? 0 : pos;
assign acc_next = (acc << 3) + (acc << 1) + p_data[3:0];
assign bad_now = char_bad || (bad && (k != 0));

always_comb begin
    case(k)
        0:  char_bad = (p_data != "P");
        1:  char_bad = (p_data != "X");
        2:  char_bad = (p_data != ":");
        3,4,5,6,7,8,9,10,11: char_bad = (p_data < "0") || (p_data > "9");
        default: char_bad = 1;
    endcase
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        pos <= 0;
        acc <= 0;
        price <= 0;
        hit <= 0;
        pend <= 0;
        bad <= 0;
        fire <= 0;
        cancel <= 0;
        pend <= 0;
    end else begin
        hit <= 0;
        fire <= 0;
        cancel <= 0;
        if (p_valid) begin
            if (k < 15) pos <= k + 1;
            bad <= bad_now;
            if(k < 3) begin
                acc <= 0;
            end else begin
                acc <= acc_next;
            end
            if(p_last && !bad_now && ((k > 3) || (k == 3))) begin
                price <= acc_next;
                if(acc_next < thresh) begin
                    hit <= 1;
                    pend <= 1;
                end
            end
        end
        if(f_done) begin
            fire <= pend && f_ok;
            cancel <= pend && !f_ok;
            pend <= 0;
        end
    end
end

endmodule

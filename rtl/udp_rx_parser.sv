module udp_rx_parser #(
parameter logic [47:0] MY_MAC = 48'h02_00_00_00_AA_01,
parameter logic [31:0] MY_IP = 32'hC0_A8_01_32,
parameter logic [15:0] MY_PORT = 16'd6000
)(
input logic clk,
input logic rst_n,
input logic [7:0] s_data,
input logic s_valid,
input logic s_sof,
input logic s_eof,
input logic s_good,
output logic [7:0] p_data,
output logic p_valid,
output logic p_sof,
output logic p_last,
output logic hdr_ok,
output logic [47:0] src_mac,
output logic [31:0] src_ip,
output logic [15:0] src_port,
output logic [15:0] udp_len,
output logic f_done,
output logic f_ok
);

logic [10:0] idx;
logic [10:0] i;
logic [7:0] prev;
logic [15:0] w;
logic [47:0] dmac;
logic [31:0] dip;
logic [19:0] csum;
logic [15:0] fold;
logic bad;
logic [15:0] pay_end;
logic [16:0] f1;

assign i = s_sof ? 0 : idx;
assign w = {prev, s_data};
assign f1 = csum[15:0] + csum[19:16];
assign fold = f1[15:0] + f1[16];

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        prev <= '0;
        idx <= '0;
    end else if (s_valid) begin
        prev <= s_data;
        if(s_sof || (idx < 11'h7FF)) idx <= i + 1;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
       bad <= '0;
       hdr_ok <= '0;
       csum <= '0;
       dmac <= '0;
       src_mac <= '0;
       udp_len <= '0;
       pay_end <= '0;
       p_data <= '0;
       p_valid <= '0;
       p_sof <= '0;
       p_last <= '0;
       f_done <= '0;
       f_ok <= '0; 
    end else begin
        p_valid <= 0; 
        p_sof <= 0; 
        p_last <= 0; 
        f_done <= 0;
        if (s_valid) begin
           if((i == 0) && s_sof) begin
            bad <= '0;
            hdr_ok <= '0;
            csum <= '0;
            dmac <= {dmac[39:0], s_data};
           end
           if ((0<i) && (i<5)) begin
            dmac <= {dmac[39:0], s_data};
           end
           if (i == 5) begin
            if(MY_MAC != {dmac[39:0], s_data}) bad <= 1;
           end
           if ((5<i) && (i<12)) begin
            src_mac <= {src_mac[39:0], s_data};
           end
           if (i == 13) begin
            if(w != 16'h0800) bad <= 1;
           end
           if (i == 14) begin
            if(s_data != 8'h45) bad <= 1;
           end
           if ((i == 15) || ((16<i) && (i<34) && ((i%2) == 1))) begin
            csum <= csum + w;
           end
           if (i == 21) begin
            if ((w & 16'h3FFF) != 0) bad <= 1;
           end
           if (i == 23) begin
            if(s_data != 8'h11) bad <= 1;
           end
           if ((25<i) && (i<30)) begin
            src_ip <= {src_ip[23:0], s_data};
           end
           if ((29<i) && (i<34)) begin
            dip <= {dip[23:0], s_data};
           end
           if (i == 33) begin
            if({dip[23:0], s_data} != MY_IP) bad <= 1;
           end
           if (i == 34) begin
            if(fold != 16'hFFFF) bad <= 1;
           end
           if (i == 35) begin
            src_port <= w;
           end
           if (i == 37) begin
            if(w != MY_PORT) bad <= 1;
           end
           if (i == 39) begin
            udp_len <= w;
            pay_end <= 34 + w;
            if(w < 8) bad <= 1;
           end
           if (i == 41) begin
            hdr_ok <= !bad;
           end
           if ((41<i) && (i<pay_end)) begin
            if(hdr_ok == 1) begin
                p_valid <= 1;
                p_data <= s_data;
                if(i == 42) p_sof <= 1;
                if(i == (pay_end-1)) p_last <= 1;
            end
           end
       end
       if (s_eof) begin    
        f_done <= 1;
        f_ok <= s_good && hdr_ok && ((idx > pay_end) || (idx == pay_end));
       end
    end
end

endmodule

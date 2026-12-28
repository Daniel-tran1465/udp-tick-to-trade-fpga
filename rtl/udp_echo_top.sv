module udp_echo_top #(
parameter int NIB_PRE = 4'h5,
parameter int NIB_SFD = 4'hD,
parameter int MIN_LEN = 64,
parameter int MAX_LEN = 1518,
parameter int PRE_NIBS = 15,
parameter int MIN_DATA = 60,
parameter int IFG_NIB = 24,
parameter logic [47:0] MY_MAC = 48'h02_00_00_00_AA_01,
parameter logic [31:0] MY_IP = 32'hC0_A8_01_32,
parameter logic [15:0] MY_PORT = 16'd6000,
parameter int MAX_PAY = 1472,
parameter int DATA_W = 9,   
parameter int ADDR_W = 4  
)(
input logic rx_clk,
input logic tx_clk,
input logic rst_n,
input logic [3:0] rxd,
input logic rx_dv,
input logic rx_er,
output logic [3:0] txd,
output logic tx_en,
output logic busy,
output logic [15:0] echo_cnt,
output logic [15:0] drop_cnt
);

logic rx_rst_n, tx_rst_n;

rst_sync rst_sync_rx(
.clk(rx_clk),
.arst_n(rst_n),
.srst_n(rx_rst_n)
);

rst_sync rst_sync_tx(
.clk(tx_clk),
.arst_n(rst_n),
.srst_n(tx_rst_n)
);

logic [7:0] m_data;
logic m_valid;
logic m_sof;
logic m_eof;
logic m_good;
logic [47:0] src_mac;
logic [31:0] src_ip;
logic [15:0] src_port;
logic [15:0] udp_len;
logic [7:0] p_data;
logic p_valid;
logic p_sof;
logic f_done, f_ok;
logic fifo_wfull;
logic [8:0] fifo_wdata;
logic fifo_winc;

logic s_valid;
logic [7:0] s_data;
logic s_last;
logic s_ready;
logic [DATA_W-1:0] rdata;
logic rempty;
logic rinc;

assign s_valid = !rempty;
assign s_data = rdata[7:0];
assign s_last = rdata[8];
assign rinc = s_valid && s_ready;

mac_rx_mii #(
.NIB_PRE(NIB_PRE),
.NIB_SFD(NIB_SFD),
.MIN_LEN(MIN_LEN),
.MAX_LEN(MAX_LEN)
)mac_rx_mii_inst(
.rx_clk(rx_clk),
.rst_n(rx_rst_n),
.rx_dv(rx_dv),
.rxd(rxd),
.rx_er(rx_er),
.m_data(m_data),
.m_valid(m_valid),
.m_sof(m_sof),
.m_eof(m_eof),
.m_good(m_good)
);

udp_rx_parser #(
.MY_MAC(MY_MAC),
.MY_IP(MY_IP),
.MY_PORT(MY_PORT)
)udp_rx_parser_inst(
.clk(rx_clk),
.rst_n(rx_rst_n),
.s_data(m_data),
.s_valid(m_valid),
.s_sof(m_sof),
.s_eof(m_eof),
.s_good(m_good),
.p_data(p_data),
.p_valid(p_valid),
.p_sof(p_sof),
.p_last(),
.hdr_ok(),
.src_mac(src_mac),
.src_ip(src_ip),
.src_port(src_port),
.udp_len(udp_len),
.f_done(f_done),
.f_ok(f_ok)
);

udp_echo#(
.MY_MAC(MY_MAC),
.MY_IP(MY_IP),
.MY_PORT(MY_PORT),
.MAX_PAY(MAX_PAY)
)udp_echo_inst(
.clk(rx_clk),
.rst_n(rx_rst_n),
.p_data(p_data),
.p_valid(p_valid),
.p_sof(p_sof),
.src_mac(src_mac),
.src_ip(src_ip),
.src_port(src_port),
.udp_len(udp_len),
.f_done(f_done),
.f_ok(f_ok),
.fifo_wfull(fifo_wfull),
.fifo_wdata(fifo_wdata),
.fifo_winc(fifo_winc),
.busy(busy),
.echo_cnt(echo_cnt),
.drop_cnt(drop_cnt)
);

async_fifo#(
.DATA_W(DATA_W),   
.ADDR_W(ADDR_W)  
)async_fifo_inst(
.wclk(rx_clk), 
.wrst_n(rx_rst_n), 
.winc(fifo_winc),
.wdata(fifo_wdata),
.wfull(fifo_wfull),

.rclk(tx_clk), 
.rrst_n(tx_rst_n), 
.rinc(rinc),
.rdata(rdata),
.rempty(rempty)
);

mac_tx_mii#(
.NIB_PRE(NIB_PRE),
.NIB_SFD(NIB_SFD),
.PRE_NIBS(PRE_NIBS),
.MIN_DATA(MIN_DATA),
.IFG_NIB(IFG_NIB)
)mac_tx_mii_inst(
.tx_clk(tx_clk),
.rst_n(tx_rst_n),
.s_data(s_data),
.s_valid(s_valid),
.s_last(s_last),
.s_ready(s_ready),
.txd(txd),
.tx_en(tx_en)
);

endmodule

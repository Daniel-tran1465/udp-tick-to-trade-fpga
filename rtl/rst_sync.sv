module rst_sync(
input logic clk,
input logic arst_n,
output logic srst_n
);

logic q1;

always_ff @(posedge clk or negedge arst_n) begin
    if(!arst_n) begin
        q1 <= 0;
        srst_n <= 0;
    end else begin
        if(arst_n) begin
            q1 <= 1;
            srst_n <= q1;
        end
    end
end

endmodule

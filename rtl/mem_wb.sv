module mem_wb (
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] mem_read_data,
    input  logic [31:0] mem_alu_result,
    input  logic [31:0] mem_pc_plus4,
    input  logic [4:0]  mem_rd,
    input  logic        mem_reg_write,
    input  logic [1:0]  mem_result_src,
    input  logic        mem_valid,
    output logic [31:0] wb_read_data,
    output logic [31:0] wb_alu_result,
    output logic [31:0] wb_pc_plus4,
    output logic [4:0]  wb_rd,
    output logic        wb_reg_write,
    output logic [1:0]  wb_result_src,
    output logic        wb_valid
);
    always_ff @(posedge clk) begin
        if (rst) begin
            wb_read_data   <= 32'd0;
            wb_alu_result  <= 32'd0;
            wb_pc_plus4    <= 32'd0;
            wb_rd          <= 5'd0;
            wb_reg_write   <= 1'b0;
            wb_result_src  <= 2'b00;
            wb_valid       <= 1'b0;
        end else begin
            wb_read_data   <= mem_read_data;
            wb_alu_result  <= mem_alu_result;
            wb_pc_plus4    <= mem_pc_plus4;
            wb_rd          <= mem_rd;
            wb_reg_write   <= mem_reg_write;
            wb_result_src  <= mem_result_src;
            wb_valid       <= mem_valid;
        end
    end
endmodule

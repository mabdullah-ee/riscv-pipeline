module ex_mem (
    input  logic        clk,
    input  logic        rst,
    input  logic        flush_m,
    input  logic [31:0] ex_alu_result,
    input  logic [31:0] ex_store_data,
    input  logic [31:0] ex_pc_plus4,
    input  logic [4:0]  ex_rd,
    input  logic [2:0]  ex_funct3,
    input  logic        ex_reg_write,
    input  logic        ex_mem_read,
    input  logic        ex_mem_write,
    input  logic [1:0]  ex_result_src,
    input  logic        ex_valid,
    output logic [31:0] mem_alu_result,
    output logic [31:0] mem_store_data,
    output logic [31:0] mem_pc_plus4,
    output logic [4:0]  mem_rd,
    output logic [2:0]  mem_funct3,
    output logic        mem_reg_write,
    output logic        mem_mem_read,
    output logic        mem_mem_write,
    output logic [1:0]  mem_result_src,
    output logic        mem_valid
);
    always_ff @(posedge clk) begin
        if (rst || flush_m) begin
            mem_alu_result <= 32'd0;
            mem_store_data <= 32'd0;
            mem_pc_plus4   <= 32'd0;
            mem_rd         <= 5'd0;
            mem_funct3     <= 3'd0;
            mem_reg_write  <= 1'b0;
            mem_mem_read   <= 1'b0;
            mem_mem_write  <= 1'b0;
            mem_result_src <= 2'b00;
            mem_valid      <= 1'b0;
        end else begin
            mem_alu_result <= ex_alu_result;
            mem_store_data <= ex_store_data;
            mem_pc_plus4   <= ex_pc_plus4;
            mem_rd         <= ex_rd;
            mem_funct3     <= ex_funct3;
            mem_reg_write  <= ex_reg_write;
            mem_mem_read   <= ex_mem_read;
            mem_mem_write  <= ex_mem_write;
            mem_result_src <= ex_result_src;
            mem_valid      <= ex_valid;
        end
    end
endmodule

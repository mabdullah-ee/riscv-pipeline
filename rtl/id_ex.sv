module id_ex (
    input  logic        clk,
    input  logic        rst,
    input  logic        flush_e,
    input  logic [31:0] id_pc,
    input  logic [31:0] id_rs1_data,
    input  logic [31:0] id_rs2_data,
    input  logic [31:0] id_imm,
    input  logic [4:0]  id_rs1,
    input  logic [4:0]  id_rs2,
    input  logic [4:0]  id_rd,
    input  logic [2:0]  id_funct3,
    input  logic        id_reg_write,
    input  logic        id_mem_read,
    input  logic        id_mem_write,
    input  logic        id_branch,
    input  logic        id_jump,
    input  logic        id_jalr,
    input  logic        id_alu_src_b,
    input  logic [1:0]  id_result_src,
    input  logic [1:0]  id_alu_a_sel,
    input  logic [3:0]  id_alu_ctrl,
    input  logic        id_pred_taken,
    input  logic [31:0] id_pred_target,
    input  logic        id_valid,
    output logic [31:0] ex_pc,
    output logic [31:0] ex_rs1_data,
    output logic [31:0] ex_rs2_data,
    output logic [31:0] ex_imm,
    output logic [4:0]  ex_rs1,
    output logic [4:0]  ex_rs2,
    output logic [4:0]  ex_rd,
    output logic [2:0]  ex_funct3,
    output logic        ex_reg_write,
    output logic        ex_mem_read,
    output logic        ex_mem_write,
    output logic        ex_branch,
    output logic        ex_jump,
    output logic        ex_jalr,
    output logic        ex_alu_src_b,
    output logic [1:0]  ex_result_src,
    output logic [1:0]  ex_alu_a_sel,
    output logic [3:0]  ex_alu_ctrl,
    output logic        ex_pred_taken,
    output logic [31:0] ex_pred_target,
    output logic        ex_valid
);
    always_ff @(posedge clk) begin
        if (rst || flush_e) begin
            ex_pc          <= 32'd0;
            ex_rs1_data    <= 32'd0;
            ex_rs2_data    <= 32'd0;
            ex_imm         <= 32'd0;
            ex_rs1         <= 5'd0;
            ex_rs2         <= 5'd0;
            ex_rd          <= 5'd0;
            ex_funct3      <= 3'd0;
            ex_reg_write   <= 1'b0;
            ex_mem_read    <= 1'b0;
            ex_mem_write   <= 1'b0;
            ex_branch      <= 1'b0;
            ex_jump        <= 1'b0;
            ex_jalr        <= 1'b0;
            ex_alu_src_b   <= 1'b0;
            ex_result_src  <= 2'b00;
            ex_alu_a_sel   <= 2'b00;
            ex_alu_ctrl    <= 4'b0000;
            ex_pred_taken  <= 1'b0;
            ex_pred_target <= 32'd0;
            ex_valid       <= 1'b0;
        end else begin
            ex_pc          <= id_pc;
            ex_rs1_data    <= id_rs1_data;
            ex_rs2_data    <= id_rs2_data;
            ex_imm         <= id_imm;
            ex_rs1         <= id_rs1;
            ex_rs2         <= id_rs2;
            ex_rd          <= id_rd;
            ex_funct3      <= id_funct3;
            ex_reg_write   <= id_reg_write;
            ex_mem_read    <= id_mem_read;
            ex_mem_write   <= id_mem_write;
            ex_branch      <= id_branch;
            ex_jump        <= id_jump;
            ex_jalr        <= id_jalr;
            ex_alu_src_b   <= id_alu_src_b;
            ex_result_src  <= id_result_src;
            ex_alu_a_sel   <= id_alu_a_sel;
            ex_alu_ctrl    <= id_alu_ctrl;
            ex_pred_taken  <= id_pred_taken;
            ex_pred_target <= id_pred_target;
            ex_valid       <= id_valid;
        end
    end
endmodule
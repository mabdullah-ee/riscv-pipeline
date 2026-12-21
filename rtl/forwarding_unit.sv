module forwarding_unit (
    input  logic [4:0] ex_rs1,
    input  logic [4:0] ex_rs2,
    input  logic [4:0] mem_rd,
    input  logic [4:0] wb_rd,
    input  logic       mem_reg_write,
    input  logic       wb_reg_write,
    output logic [1:0] fwd_a,
    output logic [1:0] fwd_b
);
    // Forwarding encodings:
    //   2'b00 : ID/EX operand (no forward)
    //   2'b01 : MEM/WB wb_data
    //   2'b10 : EX/MEM mem_fwd_data (highest priority - newest value)
    always_comb begin
        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs1)) begin
            fwd_a = 2'b10;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs1)) begin
            fwd_a = 2'b01;
        end else begin
            fwd_a = 2'b00;
        end

        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs2)) begin
            fwd_b = 2'b10;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs2)) begin
            fwd_b = 2'b01;
        end else begin
            fwd_b = 2'b00;
        end
    end
endmodule

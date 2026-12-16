module if_id (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall_d,
    input  logic        flush_d,
    input  logic [31:0] if_pc,
    input  logic [31:0] if_instr,
    input  logic        if_pred_taken,
    input  logic [31:0] if_pred_target,
    input  logic        if_valid,
    output logic [31:0] id_pc,
    output logic [31:0] id_instr,
    output logic        id_pred_taken,
    output logic [31:0] id_pred_target,
    output logic        id_valid
);
    always_ff @(posedge clk) begin
        if (rst || flush_d) begin
            id_pc          <= 32'd0;
            id_instr       <= 32'h00000013; // NOP
            id_pred_taken  <= 1'b0;
            id_pred_target <= 32'd0;
            id_valid       <= 1'b0;
        end else if (!stall_d) begin
            id_pc          <= if_pc;
            id_instr       <= if_instr;
            id_pred_taken  <= if_pred_taken;
            id_pred_target <= if_pred_target;
            id_valid       <= if_valid;
        end
    end
endmodule
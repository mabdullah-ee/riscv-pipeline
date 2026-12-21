module alu (
    input  logic [31:0] alu_a,
    input  logic [31:0] alu_b,
    input  logic [3:0]  alu_ctrl,
    output logic [31:0] alu_result,
    output logic        zero_flag
);
    logic signed [31:0] alu_a_signed;
    logic signed [31:0] alu_b_signed;
    logic [4:0]         shamt;

    assign alu_a_signed = alu_a;
    assign alu_b_signed = alu_b;
    assign shamt        = alu_b[4:0];

    always_comb begin
        case (alu_ctrl)
            4'b0000: alu_result = alu_a + alu_b;                                    // ADD
            4'b0001: alu_result = alu_a - alu_b;                                    // SUB
            4'b0010: alu_result = alu_a & alu_b;                                    // AND
            4'b0011: alu_result = alu_a | alu_b;                                    // OR
            4'b0100: alu_result = alu_a ^ alu_b;                                    // XOR
            4'b0101: alu_result = alu_a << shamt;                                   // SLL
            4'b0110: alu_result = alu_a >> shamt;                                   // SRL
            4'b0111: alu_result = alu_a_signed >>> shamt;                           // SRA
            4'b1000: alu_result = (alu_a_signed < alu_b_signed) ? 32'd1 : 32'd0;    // SLT
            4'b1001: alu_result = (alu_a < alu_b) ? 32'd1 : 32'd0;                  // SLTU
            default: alu_result = 32'd0;
        endcase
    end

    assign zero_flag = (alu_result == 32'd0);
endmodule

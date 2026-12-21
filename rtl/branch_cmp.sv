module branch_cmp (
    input  logic [31:0] cmp_a,
    input  logic [31:0] cmp_b,
    input  logic [2:0]  funct3,
    output logic        cmp_taken
);
    logic signed [31:0] cmp_a_signed;
    logic signed [31:0] cmp_b_signed;

    assign cmp_a_signed = cmp_a;
    assign cmp_b_signed = cmp_b;

    always_comb begin
        case (funct3)
            3'b000:  cmp_taken = (cmp_a == cmp_b);                  // BEQ
            3'b001:  cmp_taken = (cmp_a != cmp_b);                  // BNE
            3'b100:  cmp_taken = (cmp_a_signed < cmp_b_signed);     // BLT
            3'b101:  cmp_taken = (cmp_a_signed >= cmp_b_signed);    // BGE
            3'b110:  cmp_taken = (cmp_a < cmp_b);                   // BLTU
            3'b111:  cmp_taken = (cmp_a >= cmp_b);                  // BGEU
            default: cmp_taken = 1'b0;
        endcase
    end
endmodule

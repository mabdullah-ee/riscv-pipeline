module control (
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic [6:0] funct7,
    output logic       reg_write,
    output logic       mem_read,
    output logic       mem_write,
    output logic       branch,
    output logic       jump,
    output logic       jalr,
    output logic       alu_src_b,
    output logic [1:0] result_src,
    output logic [1:0] alu_a_sel,
    output logic [3:0] alu_ctrl
);
    always_comb begin
        reg_write  = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        branch     = 1'b0;
        jump       = 1'b0;
        jalr       = 1'b0;
        alu_src_b  = 1'b0;
        result_src = 2'b00;
        alu_a_sel  = 2'b00;
        alu_ctrl   = 4'b0000;

        unique case (opcode)
            7'b0110011: begin // R-type
                reg_write = 1'b1;
                alu_src_b = 1'b0;
                alu_a_sel = 2'b00;
                unique case (funct3)
                    3'b000:  alu_ctrl = funct7[5] ? 4'b0001 : 4'b0000; // SUB / ADD
                    3'b111:  alu_ctrl = 4'b0010; // AND
                    3'b110:  alu_ctrl = 4'b0011; // OR
                    3'b100:  alu_ctrl = 4'b0100; // XOR
                    3'b001:  alu_ctrl = 4'b0101; // SLL
                    3'b101:  alu_ctrl = funct7[5] ? 4'b0111 : 4'b0110; // SRA / SRL
                    3'b010:  alu_ctrl = 4'b1000; // SLT
                    3'b011:  alu_ctrl = 4'b1001; // SLTU
                    default: alu_ctrl = 4'b0000;
                endcase
            end

            7'b0010011: begin // I-type ALU
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                alu_a_sel = 2'b00;
                unique case (funct3)
                    3'b000:  alu_ctrl = 4'b0000; // ADDI
                    3'b111:  alu_ctrl = 4'b0010; // ANDI
                    3'b110:  alu_ctrl = 4'b0011; // ORI
                    3'b100:  alu_ctrl = 4'b0100; // XORI
                    3'b001:  alu_ctrl = 4'b0101; // SLLI
                    3'b101:  alu_ctrl = funct7[5] ? 4'b0111 : 4'b0110; // SRAI / SRLI
                    3'b010:  alu_ctrl = 4'b1000; // SLTI
                    3'b011:  alu_ctrl = 4'b1001; // SLTIU
                    default: alu_ctrl = 4'b0000;
                endcase
            end

            7'b0000011: begin // LW
                reg_write  = 1'b1;
                mem_read   = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b01;
                alu_a_sel  = 2'b00;
                alu_ctrl   = 4'b0000;
            end

            7'b0100011: begin // SW
                mem_write = 1'b1;
                alu_src_b = 1'b1;
                alu_a_sel = 2'b00;
                alu_ctrl  = 4'b0000;
            end

            7'b1100011: begin // Conditional branches (resolved in EX)
                branch    = 1'b1;
                alu_a_sel = 2'b00;
                alu_src_b = 1'b0;
            end

            7'b1101111: begin // JAL
                reg_write  = 1'b1;
                jump       = 1'b1;
                result_src = 2'b10;
            end

            7'b1100111: begin // JALR
                reg_write  = 1'b1;
                jalr       = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b10;
                alu_a_sel  = 2'b00;
                alu_ctrl   = 4'b0000;
            end

            7'b0110111: begin // LUI (zero A-operand + imm)
                reg_write = 1'b1;
                alu_a_sel = 2'b10;
                alu_src_b = 1'b1;
                alu_ctrl  = 4'b0000;
            end

            7'b0010111: begin // AUIPC (PC + imm)
                reg_write = 1'b1;
                alu_a_sel = 2'b01;
                alu_src_b = 1'b1;
                alu_ctrl  = 4'b0000;
            end

            default: begin
                // Keep all control bits de-asserted
            end
        endcase
    end
endmodule
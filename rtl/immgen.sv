module immgen (
    input  logic [31:0] id_instr,
    output logic [31:0] id_imm
);
    logic [6:0] opcode;
    assign opcode = id_instr[6:0];

    always_comb begin
        unique case (opcode)
            7'b0010011, // I-type ALU
            7'b0000011, // lw
            7'b1100111: // jalr
                id_imm = {{20{id_instr[31]}}, id_instr[31:20]};

            7'b0100011: // S-type (sw)
                id_imm = {{20{id_instr[31]}}, id_instr[31:25], id_instr[11:7]};

            7'b1100011: // B-type (branches)
                id_imm = {{19{id_instr[31]}}, id_instr[31], id_instr[7], id_instr[30:25], id_instr[11:8], 1'b0};

            7'b0110111, // lui
            7'b0010111: // auipc
                id_imm = {id_instr[31:12], 12'b0};

            7'b1101111: // J-type (jal)
                id_imm = {{11{id_instr[31]}}, id_instr[31], id_instr[19:12], id_instr[20], id_instr[30:21], 1'b0};

            default:
                id_imm = 32'd0;
        endcase
    end
endmodule
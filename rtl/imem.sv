module imem #(
    parameter int WORDS = 1024,
    parameter string HEX_FILE = "program.hex"
) (
    input  logic [31:0] if_pc,
    output logic [31:0] if_instr
);
    logic [31:0] mem [0:WORDS-1];

    initial begin
        $readmemh(HEX_FILE, mem);
    end

    assign if_instr = mem[if_pc[11:2]];
endmodule
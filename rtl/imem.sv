module imem #(
    parameter int WORDS = 1024,
    parameter string HEX_FILE = "program.hex"
) (
    input  logic [31:0] if_pc,
    output logic [31:0] if_instr
);
    localparam int ADDR_W = $clog2(WORDS);

    logic [31:0] mem [0:WORDS-1];
    integer i;

    initial begin
        for (i = 0; i < WORDS; i = i + 1) begin
            mem[i] = 32'h00000013; // Architectural NOP (addi x0, x0, 0)
        end
        $readmemh(HEX_FILE, mem);
    end

    assign if_instr = mem[if_pc[ADDR_W+1:2]];
endmodule
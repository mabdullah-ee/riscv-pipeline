module dmem #(
    parameter int WORDS = 1024
) (
    input  logic        clk,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [31:0] addr,
    input  logic [31:0] write_data,
    output logic [31:0] read_data
);
    localparam int ADDR_W = $clog2(WORDS);

    logic [31:0] mem [0:WORDS-1];
    logic [ADDR_W-1:0] word_addr;
    integer i;

    initial begin
        for (i = 0; i < WORDS; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    assign word_addr = addr[ADDR_W+1:2];

    // Combinational read
    always_comb begin
        if (mem_read) begin
            read_data = mem[word_addr];
        end else begin
            read_data = 32'd0;
        end
    end

    // Synchronous write
    always_ff @(posedge clk) begin
        if (mem_write) begin
            mem[word_addr] <= write_data;
        end
    end
endmodule

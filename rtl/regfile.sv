module regfile (
    input  logic        clk,
    input  logic        rst,
    input  logic [4:0]  id_rs1,
    input  logic [4:0]  id_rs2,
    output logic [31:0] id_rs1_data,
    output logic [31:0] id_rs2_data,
    input  logic        wb_reg_write,
    input  logic [4:0]  wb_rd,
    input  logic [31:0] wb_data
);
    logic [31:0] regs [0:31];
    integer i;

    always_ff @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'd0;
            end
        end else if (wb_reg_write && (wb_rd != 5'd0)) begin
            regs[wb_rd] <= wb_data;
        end
    end

    always_comb begin
        if (id_rs1 == 5'd0) begin
            id_rs1_data = 32'd0;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == id_rs1)) begin
            id_rs1_data = wb_data;
        end else begin
            id_rs1_data = regs[id_rs1];
        end

        if (id_rs2 == 5'd0) begin
            id_rs2_data = 32'd0;
        end else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == id_rs2)) begin
            id_rs2_data = wb_data;
        end else begin
            id_rs2_data = regs[id_rs2];
        end
    end
endmodule
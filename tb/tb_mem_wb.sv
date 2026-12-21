`timescale 1ns/1ps

module tb_mem_wb;
    logic        clk, rst;
    logic [31:0] mem_read_data, mem_alu_result, mem_pc_plus4;
    logic [4:0]  mem_rd;
    logic        mem_reg_write;
    logic [1:0]  mem_result_src;
    logic        mem_valid;

    logic [31:0] wb_read_data, wb_alu_result, wb_pc_plus4;
    logic [4:0]  wb_rd;
    logic        wb_reg_write;
    logic [1:0]  wb_result_src;
    logic        wb_valid;

    int err_cnt = 0;

    mem_wb u_dut (
        .clk(clk),
        .rst(rst),
        .mem_read_data(mem_read_data),
        .mem_alu_result(mem_alu_result),
        .mem_pc_plus4(mem_pc_plus4),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .mem_result_src(mem_result_src),
        .mem_valid(mem_valid),
        .wb_read_data(wb_read_data),
        .wb_alu_result(wb_alu_result),
        .wb_pc_plus4(wb_pc_plus4),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_reg_write),
        .wb_result_src(wb_result_src),
        .wb_valid(wb_valid)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic check_cond(input bit cond, input string msg);
        if (!cond) begin
            $display("FAIL: %s", msg);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        rst            = 1'b1;
        mem_read_data  = 32'hDEAD_C0DE;
        mem_alu_result = 32'h0000_1000;
        mem_pc_plus4   = 32'h0000_0028;
        mem_rd         = 5'd12;
        mem_reg_write  = 1'b1;
        mem_result_src = 2'b01;
        mem_valid      = 1'b1;

        @(posedge clk); #1;
        check_cond(wb_read_data === 32'd0 && wb_alu_result === 32'd0 &&
                   wb_pc_plus4 === 32'd0 && wb_rd === 5'd0 &&
                   wb_reg_write === 1'b0 && wb_result_src === 2'b00 &&
                   wb_valid === 1'b0,
                   "Reset clears all MEM/WB outputs");

        rst = 1'b0;
        @(posedge clk); #1;
        check_cond(wb_read_data === 32'hDEAD_C0DE && wb_alu_result === 32'h0000_1000 &&
                   wb_pc_plus4 === 32'h0000_0028 && wb_rd === 5'd12 &&
                   wb_reg_write === 1'b1 && wb_result_src === 2'b01 &&
                   wb_valid === 1'b1,
                   "Normal latch propagates all MEM/WB fields");

        mem_reg_write = 1'b0;
        mem_valid     = 1'b0;
        @(posedge clk); #1;
        check_cond(wb_reg_write === 1'b0 && wb_valid === 1'b0,
                   "Bubble propagates zero reg_write and valid");

        if (err_cnt == 0) begin
            $display("PASS: tb_mem_wb (all 3 checks passed)");
        end else begin
            $display("FAIL: tb_mem_wb (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

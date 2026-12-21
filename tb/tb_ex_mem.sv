`timescale 1ns/1ps

module tb_ex_mem;
    logic        clk, rst, flush_m;
    logic [31:0] ex_alu_result, ex_store_data, ex_pc_plus4;
    logic [4:0]  ex_rd;
    logic [2:0]  ex_funct3;
    logic        ex_reg_write, ex_mem_read, ex_mem_write;
    logic [1:0]  ex_result_src;
    logic        ex_valid;

    logic [31:0] mem_alu_result, mem_store_data, mem_pc_plus4;
    logic [4:0]  mem_rd;
    logic [2:0]  mem_funct3;
    logic        mem_reg_write, mem_mem_read, mem_mem_write;
    logic [1:0]  mem_result_src;
    logic        mem_valid;

    int err_cnt = 0;

    ex_mem u_dut (
        .clk(clk),
        .rst(rst),
        .flush_m(flush_m),
        .ex_alu_result(ex_alu_result),
        .ex_store_data(ex_store_data),
        .ex_pc_plus4(ex_pc_plus4),
        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),
        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),
        .ex_result_src(ex_result_src),
        .ex_valid(ex_valid),
        .mem_alu_result(mem_alu_result),
        .mem_store_data(mem_store_data),
        .mem_pc_plus4(mem_pc_plus4),
        .mem_rd(mem_rd),
        .mem_funct3(mem_funct3),
        .mem_reg_write(mem_reg_write),
        .mem_mem_read(mem_mem_read),
        .mem_mem_write(mem_mem_write),
        .mem_result_src(mem_result_src),
        .mem_valid(mem_valid)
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
        rst           = 1'b1;
        flush_m       = 1'b0;
        ex_alu_result = 32'hAAAA_BBBB;
        ex_store_data = 32'h1122_3344;
        ex_pc_plus4   = 32'h0000_0014;
        ex_rd         = 5'd7;
        ex_funct3     = 3'b010;
        ex_reg_write  = 1'b1;
        ex_mem_read   = 1'b1;
        ex_mem_write  = 1'b1;
        ex_result_src = 2'b10;
        ex_valid      = 1'b1;

        @(posedge clk); #1;
        check_cond(mem_alu_result === 32'd0 && mem_store_data === 32'd0 &&
                   mem_pc_plus4 === 32'd0 && mem_rd === 5'd0 &&
                   mem_funct3 === 3'd0 && mem_reg_write === 1'b0 &&
                   mem_mem_read === 1'b0 && mem_mem_write === 1'b0 &&
                   mem_result_src === 2'b00 && mem_valid === 1'b0,
                   "Reset clears all EX/MEM outputs");

        // Normal latch
        rst = 1'b0;
        @(posedge clk); #1;
        check_cond(mem_alu_result === 32'hAAAA_BBBB && mem_store_data === 32'h1122_3344 &&
                   mem_pc_plus4 === 32'h0000_0014 && mem_rd === 5'd7 &&
                   mem_funct3 === 3'b010 && mem_reg_write === 1'b1 &&
                   mem_mem_read === 1'b1 && mem_mem_write === 1'b1 &&
                   mem_result_src === 2'b10 && mem_valid === 1'b1,
                   "Normal latch propagates all EX/MEM fields");

        // Flush bubble insertion
        flush_m = 1'b1;
        @(posedge clk); #1;
        check_cond(mem_reg_write === 1'b0 && mem_mem_read === 1'b0 &&
                   mem_mem_write === 1'b0 && mem_valid === 1'b0 &&
                   mem_alu_result === 32'd0 && mem_rd === 5'd0,
                   "flush_m clears control signals, valid, and data");

        if (err_cnt == 0) begin
            $display("PASS: tb_ex_mem (all 3 checks passed)");
        end else begin
            $display("FAIL: tb_ex_mem (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

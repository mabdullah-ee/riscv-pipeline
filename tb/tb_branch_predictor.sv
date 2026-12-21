`timescale 1ns/1ps

module tb_branch_predictor;
    logic        clk;
    logic        rst;
    logic [31:0] if_pc;
    logic        if_pred_taken_m2;
    logic [31:0] if_pred_target_m2;
    logic        if_pred_taken_m0;
    logic [31:0] if_pred_target_m0;
    logic        upd_en;
    logic [31:0] upd_pc;
    logic        upd_taken;
    logic [31:0] upd_target;

    int err_cnt = 0;

    branch_predictor #(
        .BP_MODE(2'd2),
        .IDX(5)
    ) u_dut_m2 (
        .clk(clk),
        .rst(rst),
        .if_pc(if_pc),
        .if_pred_taken(if_pred_taken_m2),
        .if_pred_target(if_pred_target_m2),
        .upd_en(upd_en),
        .upd_pc(upd_pc),
        .upd_taken(upd_taken),
        .upd_target(upd_target)
    );

    branch_predictor #(
        .BP_MODE(2'd0),
        .IDX(5)
    ) u_dut_m0 (
        .clk(clk),
        .rst(rst),
        .if_pc(if_pc),
        .if_pred_taken(if_pred_taken_m0),
        .if_pred_target(if_pred_target_m0),
        .upd_en(upd_en),
        .upd_pc(upd_pc),
        .upd_taken(upd_taken),
        .upd_target(upd_target)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic check_cond(input bit cond, input string msg);
        if (!cond) begin
            $display("FAIL [%s] (t=%0t)", msg, $time);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        rst        = 1'b1;
        if_pc      = 32'h0000_0020;
        upd_en     = 1'b0;
        upd_pc     = 32'd0;
        upd_taken  = 1'b0;
        upd_target = 32'd0;

        repeat (2) @(posedge clk);
        #1;
        rst = 1'b0;

        // 1. After reset: BTB invalid -> not taken
        check_cond(if_pred_taken_m2 === 1'b0, "Cold miss predicts NT");
        check_cond(if_pred_taken_m0 === 1'b0, "Mode 0 always NT");

        // 2. First taken update: 2'b01 (WNT) -> 2'b10 (WT) + allocate BTB
        upd_en     = 1'b1;
        upd_pc     = 32'h0000_0020;
        upd_taken  = 1'b1;
        upd_target = 32'h0000_0008;
        @(posedge clk); #1;
        upd_en     = 1'b0;

        check_cond(if_pred_taken_m2 === 1'b1, "After 1st taken (01->10): predicts Taken");
        check_cond(if_pred_target_m2 === 32'h0000_0008, "BTB supplies trained target");
        check_cond(if_pred_taken_m0 === 1'b0 && if_pred_target_m0 === 32'd0, "Mode 0 ignores updates");

        // 3. Full-PC tag check: aliasing PC (same index bits [6:2], different upper bits) must miss!
        if_pc = 32'h0000_0120;
        #1;
        check_cond(if_pred_taken_m2 === 1'b0, "Aliasing PC with same index misses BTB tag");

        // Restore original PC
        if_pc = 32'h0000_0020;
        #1;
        check_cond(if_pred_taken_m2 === 1'b1, "Original PC still hits");

        // 4. Saturate to Strongly Taken (10->11, 11->11)
        upd_en    = 1'b1;
        upd_taken = 1'b1;
        @(posedge clk); #1; // 10 -> 11
        @(posedge clk); #1; // 11 -> 11 (saturates)
        check_cond(u_dut_m2.bht[5'd8] === 2'b11, "Counter saturates at 2'b11");
        check_cond(if_pred_taken_m2 === 1'b1, "Strongly Taken predicts Taken");

        // 5. One Not-Taken from ST: 11 -> 10 (still Taken!)
        upd_taken = 1'b0;
        @(posedge clk); #1;
        check_cond(u_dut_m2.bht[5'd8] === 2'b10, "11 -> 10 on single NT");
        check_cond(if_pred_taken_m2 === 1'b1, "10 still predicts Taken (hysteresis)");

        // 6. Second Not-Taken: 10 -> 01 (now Not-Taken)
        @(posedge clk); #1;
        check_cond(u_dut_m2.bht[5'd8] === 2'b01, "10 -> 01 on 2nd NT");
        check_cond(if_pred_taken_m2 === 1'b0, "01 predicts Not-Taken");

        // 7. Saturate at Strongly Not-Taken: 01 -> 00 -> 00
        @(posedge clk); #1; // 01 -> 00
        @(posedge clk); #1; // 00 -> 00 (saturates)
        upd_en = 1'b0;
        check_cond(u_dut_m2.bht[5'd8] === 2'b00, "Counter saturates at 2'b00");
        check_cond(if_pred_taken_m2 === 1'b0, "Strongly Not-Taken predicts NT");

        if (err_cnt == 0) begin
            $display("PASS: tb_branch_predictor (all 13 checks passed)");
        end else begin
            $display("FAIL: tb_branch_predictor (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

`timescale 1ns/1ps

module tb_forwarding_unit;
    logic [4:0] ex_rs1, ex_rs2, mem_rd, wb_rd;
    logic       mem_reg_write, wb_reg_write;
    logic [1:0] fwd_a, fwd_b;

    int err_cnt = 0;

    forwarding_unit u_dut (
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .mem_rd(mem_rd),
        .wb_rd(wb_rd),
        .mem_reg_write(mem_reg_write),
        .wb_reg_write(wb_reg_write),
        .fwd_a(fwd_a),
        .fwd_b(fwd_b)
    );

    task automatic check_fwd(
        input logic [4:0] rs1, rs2, m_rd, w_rd,
        input logic       m_rw, w_rw,
        input logic [1:0] exp_a, exp_b,
        input string      label
    );
        ex_rs1        = rs1;
        ex_rs2        = rs2;
        mem_rd        = m_rd;
        wb_rd         = w_rd;
        mem_reg_write = m_rw;
        wb_reg_write  = w_rw;
        #1;
        if (fwd_a !== exp_a || fwd_b !== exp_b) begin
            $display("FAIL [%s]: got fwd_a=%b fwd_b=%b (exp %b %b)",
                     label, fwd_a, fwd_b, exp_a, exp_b);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        // No forwarding
        check_fwd(5'd1, 5'd2, 5'd3, 5'd4, 1'b1, 1'b1, 2'b00, 2'b00, "No match");
        check_fwd(5'd1, 5'd2, 5'd1, 5'd2, 1'b0, 1'b0, 2'b00, 2'b00, "reg_write disabled");

        // EX/MEM forwarding
        check_fwd(5'd5, 5'd6, 5'd5, 5'd0, 1'b1, 1'b0, 2'b10, 2'b00, "EX/MEM -> rs1");
        check_fwd(5'd5, 5'd6, 5'd6, 5'd0, 1'b1, 1'b0, 2'b00, 2'b10, "EX/MEM -> rs2");
        check_fwd(5'd5, 5'd5, 5'd5, 5'd0, 1'b1, 1'b0, 2'b10, 2'b10, "EX/MEM -> both rs1 & rs2");

        // MEM/WB forwarding
        check_fwd(5'd7, 5'd8, 5'd9, 5'd7, 1'b1, 1'b1, 2'b01, 2'b00, "MEM/WB -> rs1");
        check_fwd(5'd7, 5'd8, 5'd9, 5'd8, 1'b1, 1'b1, 2'b00, 2'b01, "MEM/WB -> rs2");
        check_fwd(5'd7, 5'd7, 5'd9, 5'd7, 1'b1, 1'b1, 2'b01, 2'b01, "MEM/WB -> both rs1 & rs2");

        // Double-match priority: EX/MEM MUST win over MEM/WB
        check_fwd(5'd3, 5'd4, 5'd3, 5'd3, 1'b1, 1'b1, 2'b10, 2'b00, "Double-match rs1: EX/MEM wins");
        check_fwd(5'd4, 5'd3, 5'd3, 5'd3, 1'b1, 1'b1, 2'b00, 2'b10, "Double-match rs2: EX/MEM wins");
        check_fwd(5'd3, 5'd3, 5'd3, 5'd3, 1'b1, 1'b1, 2'b10, 2'b10, "Double-match both: EX/MEM wins");

        // Simultaneous independent EX/MEM and MEM/WB
        check_fwd(5'd10, 5'd11, 5'd10, 5'd11, 1'b1, 1'b1, 2'b10, 2'b01, "EX/MEM->rs1 & MEM/WB->rs2");
        check_fwd(5'd10, 5'd11, 5'd11, 5'd10, 1'b1, 1'b1, 2'b01, 2'b10, "MEM/WB->rs1 & EX/MEM->rs2");

        // x0 forward suppression (rd == 0 MUST NEVER forward)
        check_fwd(5'd0, 5'd0, 5'd0, 5'd0, 1'b1, 1'b1, 2'b00, 2'b00, "x0 suppression both stages");
        check_fwd(5'd0, 5'd5, 5'd0, 5'd5, 1'b1, 1'b1, 2'b00, 2'b01, "x0 suppressed while rs2 forwards");

        // EX/MEM match with mem_reg_write=0 falls through to MEM/WB
        check_fwd(5'd6, 5'd6, 5'd6, 5'd6, 1'b0, 1'b1, 2'b01, 2'b01, "mem_reg_write=0 falls through to WB");

        if (err_cnt == 0) begin
            $display("PASS: tb_forwarding_unit (all 16 checks passed)");
        end else begin
            $display("FAIL: tb_forwarding_unit (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

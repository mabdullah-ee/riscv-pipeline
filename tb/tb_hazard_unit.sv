`timescale 1ns/1ps

module tb_hazard_unit;
    logic [4:0] id_rs1, id_rs2, ex_rd;
    logic       ex_mem_read, ex_redirect, id_redirect;
    logic       stall_f, stall_d, flush_d, flush_e;

    int err_cnt = 0;

    hazard_unit u_dut (
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .ex_rd(ex_rd),
        .ex_mem_read(ex_mem_read),
        .ex_redirect(ex_redirect),
        .id_redirect(id_redirect),
        .stall_f(stall_f),
        .stall_d(stall_d),
        .flush_d(flush_d),
        .flush_e(flush_e)
    );

    task automatic check_hz(
        input logic [4:0] rs1, rs2, rd,
        input logic       mr, ex_r, id_r,
        input logic       exp_sf, exp_sd, exp_fd, exp_fe,
        input string      label
    );
        id_rs1      = rs1;
        id_rs2      = rs2;
        ex_rd       = rd;
        ex_mem_read = mr;
        ex_redirect = ex_r;
        id_redirect = id_r;
        #1;
        if (stall_f !== exp_sf || stall_d !== exp_sd || flush_d !== exp_fd || flush_e !== exp_fe) begin
            $display("FAIL [%s]: got sf=%b sd=%b fd=%b fe=%b (exp %b %b %b %b)",
                     label, stall_f, stall_d, flush_d, flush_e, exp_sf, exp_sd, exp_fd, exp_fe);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        // Normal operation
        check_hz(5'd1, 5'd2, 5'd3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, "No hazard");
        check_hz(5'd1, 5'd2, 5'd1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, "Non-load match (no stall)");

        // Load-use hazards
        check_hz(5'd5, 5'd2, 5'd5, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b1, "Load-use on rs1");
        check_hz(5'd1, 5'd5, 5'd5, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b1, "Load-use on rs2");
        check_hz(5'd5, 5'd5, 5'd5, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b1, "Load-use on both rs1 & rs2");

        // x0 destination never causes load-use stall
        check_hz(5'd0, 5'd0, 5'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, "Load into x0 ignored");

        // EX redirect flushes both IF/ID and ID/EX (2-cycle penalty)
        check_hz(5'd1, 5'd2, 5'd3, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b1, 1'b1, "EX redirect alone");

        // EX redirect MUST override load-use stall (priority rule)
        check_hz(5'd5, 5'd2, 5'd5, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b1, 1'b1, "EX redirect overrides load-use");
        check_hz(5'd5, 5'd2, 5'd5, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, "EX redirect overrides both");

        // ID static BTFN redirect flushes IF/ID only (1-cycle penalty), does NOT flush ID/EX
        check_hz(5'd1, 5'd2, 5'd3, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0, "ID redirect flushes IF/ID only");

        // Load-use stall suppresses ID redirect flush so stalled branch stays in IF/ID
        check_hz(5'd5, 5'd2, 5'd5, 1'b1, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b1, "Load-use suppresses ID redirect flush");

        if (err_cnt == 0) begin
            $display("PASS: tb_hazard_unit (all 11 checks passed)");
        end else begin
            $display("FAIL: tb_hazard_unit (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

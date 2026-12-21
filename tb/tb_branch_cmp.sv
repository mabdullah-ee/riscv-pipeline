`timescale 1ns/1ps

module tb_branch_cmp;
    logic [31:0] cmp_a;
    logic [31:0] cmp_b;
    logic [2:0]  funct3;
    logic        cmp_taken;

    int err_cnt = 0;

    branch_cmp u_dut (
        .cmp_a(cmp_a),
        .cmp_b(cmp_b),
        .funct3(funct3),
        .cmp_taken(cmp_taken)
    );

    task automatic check_cmp(
        input logic [31:0] a,
        input logic [31:0] b,
        input logic [2:0]  f3,
        input logic        exp,
        input string       label
    );
        cmp_a  = a;
        cmp_b  = b;
        funct3 = f3;
        #1;
        if (cmp_taken !== exp) begin
            $display("FAIL [%s]: a=0x%08h b=0x%08h f3=%b -> got=%b exp=%b",
                     label, a, b, f3, cmp_taken, exp);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        // BEQ (3'b000)
        check_cmp(32'd10,        32'd10,        3'b000, 1'b1, "BEQ equal");
        check_cmp(32'd10,        32'd11,        3'b000, 1'b0, "BEQ not equal");
        check_cmp(32'hFFFF_FFFF, 32'hFFFF_FFFF, 3'b000, 1'b1, "BEQ -1 == -1");

        // BNE (3'b001)
        check_cmp(32'd10,        32'd10,        3'b001, 1'b0, "BNE equal");
        check_cmp(32'd10,        32'd11,        3'b001, 1'b1, "BNE not equal");

        // BLT (3'b100) - signed
        check_cmp(32'hFFFF_FFFF, 32'd1,         3'b100, 1'b1, "BLT -1 < 1");
        check_cmp(32'd1,         32'hFFFF_FFFF, 3'b100, 1'b0, "BLT 1 < -1");
        check_cmp(32'h8000_0000, 32'h7FFF_FFFF, 3'b100, 1'b1, "BLT INT_MIN < INT_MAX");
        check_cmp(32'hFFFF_FFFE, 32'hFFFF_FFFF, 3'b100, 1'b1, "BLT -2 < -1");
        check_cmp(32'd5,         32'd5,         3'b100, 1'b0, "BLT equal");

        // BGE (3'b101) - signed
        check_cmp(32'd5,         32'd5,         3'b101, 1'b1, "BGE equal");
        check_cmp(32'd1,         32'hFFFF_FFFF, 3'b101, 1'b1, "BGE 1 >= -1");
        check_cmp(32'hFFFF_FFFF, 32'd1,         3'b101, 1'b0, "BGE -1 >= 1");
        check_cmp(32'h7FFF_FFFF, 32'h8000_0000, 3'b101, 1'b1, "BGE INT_MAX >= INT_MIN");

        // BLTU (3'b110) - unsigned
        check_cmp(32'hFFFF_FFFF, 32'd1,         3'b110, 1'b0, "BLTU 0xFFFFFFFF < 1");
        check_cmp(32'd1,         32'hFFFF_FFFF, 3'b110, 1'b1, "BLTU 1 < 0xFFFFFFFF");
        check_cmp(32'h7FFF_FFFF, 32'h8000_0000, 3'b110, 1'b1, "BLTU 0x7FFFFFFF < 0x80000000");
        check_cmp(32'd0,         32'd0,         3'b110, 1'b0, "BLTU 0 < 0");

        // BGEU (3'b111) - unsigned
        check_cmp(32'hFFFF_FFFF, 32'd1,         3'b111, 1'b1, "BGEU 0xFFFFFFFF >= 1");
        check_cmp(32'd1,         32'hFFFF_FFFF, 3'b111, 1'b0, "BGEU 1 >= 0xFFFFFFFF");
        check_cmp(32'h8000_0000, 32'h8000_0000, 3'b111, 1'b1, "BGEU equal");

        // Invalid funct3
        check_cmp(32'd1,         32'd1,         3'b010, 1'b0, "Invalid funct3 010");
        check_cmp(32'd1,         32'd2,         3'b011, 1'b0, "Invalid funct3 011");

        if (err_cnt == 0) begin
            $display("PASS: tb_branch_cmp (all 23 checks passed)");
        end else begin
            $display("FAIL: tb_branch_cmp (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

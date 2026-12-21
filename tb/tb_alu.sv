`timescale 1ns/1ps

module tb_alu;
    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [3:0]  alu_ctrl;
    logic [31:0] alu_result;
    logic        zero_flag;

    int err_cnt = 0;

    alu u_dut (
        .alu_a(alu_a),
        .alu_b(alu_b),
        .alu_ctrl(alu_ctrl),
        .alu_result(alu_result),
        .zero_flag(zero_flag)
    );

    task automatic check_alu(
        input logic [31:0] a,
        input logic [31:0] b,
        input logic [3:0]  ctrl,
        input logic [31:0] exp_res,
        input logic        exp_zero,
        input string       label
    );
        alu_a    = a;
        alu_b    = b;
        alu_ctrl = ctrl;
        #1;
        if (alu_result !== exp_res || zero_flag !== exp_zero) begin
            $display("FAIL [%s]: a=0x%08h b=0x%08h ctrl=%b -> res=0x%08h (exp 0x%08h) zero=%b (exp %b)",
                     label, a, b, ctrl, alu_result, exp_res, zero_flag, exp_zero);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        // ADD (4'b0000)
        check_alu(32'd10,         32'd25,         4'b0000, 32'd35,         1'b0, "ADD basic");
        check_alu(32'hFFFF_FFFF,  32'd1,          4'b0000, 32'd0,          1'b1, "ADD wrap to zero");
        check_alu(32'h7FFF_FFFF,  32'd1,          4'b0000, 32'h8000_0000,  1'b0, "ADD signed overflow");

        // SUB (4'b0001)
        check_alu(32'd42,         32'd42,         4'b0001, 32'd0,          1'b1, "SUB equal zero");
        check_alu(32'd5,          32'd10,         4'b0001, 32'hFFFF_FFFB,  1'b0, "SUB negative");
        check_alu(32'h8000_0000,  32'd1,          4'b0001, 32'h7FFF_FFFF,  1'b0, "SUB underflow");

        // AND (4'b0010)
        check_alu(32'hF0F0_AA55,  32'h0FF0_0F0F,  4'b0010, 32'h00F0_0A05,  1'b0, "AND basic");
        check_alu(32'hAAAA_AAAA,  32'h5555_5555,  4'b0010, 32'd0,          1'b1, "AND zero");

        // OR (4'b0011)
        check_alu(32'hA000_0005,  32'h0B00_00A0,  4'b0011, 32'hAB00_00A5,  1'b0, "OR basic");
        check_alu(32'd0,          32'd0,          4'b0011, 32'd0,          1'b1, "OR zero");

        // XOR (4'b0100)
        check_alu(32'h1234_5678,  32'h1234_5678,  4'b0100, 32'd0,          1'b1, "XOR self zero");
        check_alu(32'hFFFF_0000,  32'h0F0F_F0F0,  4'b0100, 32'hF0F0_F0F0,  1'b0, "XOR mask");

        // SLL (4'b0101) - shift amount masked to b[4:0]
        check_alu(32'h0000_0001,  32'd0,          4'b0101, 32'h0000_0001,  1'b0, "SLL by 0");
        check_alu(32'h0000_0001,  32'd31,         4'b0101, 32'h8000_0000,  1'b0, "SLL by 31");
        check_alu(32'h0000_0003,  32'hFFFF_FFE4,  4'b0101, 32'h0000_0030,  1'b0, "SLL shamt mask [4:0]=4");

        // SRL (4'b0110) - zero-fill logical shift
        check_alu(32'h8000_0000,  32'd1,          4'b0110, 32'h4000_0000,  1'b0, "SRL MSB zero-fill");
        check_alu(32'h8000_0000,  32'd31,         4'b0110, 32'h0000_0001,  1'b0, "SRL by 31");
        check_alu(32'hF000_0000,  32'd36,         4'b0110, 32'h0F00_0000,  1'b0, "SRL shamt mask 36->4");

        // SRA (4'b0111) - sign-preserving arithmetic right shift
        check_alu(32'h8000_0000,  32'd1,          4'b0111, 32'hC000_0000,  1'b0, "SRA neg by 1");
        check_alu(32'h8000_0000,  32'd31,         4'b0111, 32'hFFFF_FFFF,  1'b0, "SRA neg by 31");
        check_alu(32'h7000_0000,  32'd4,          4'b0111, 32'h0700_0000,  1'b0, "SRA pos by 4");
        check_alu(32'hFFFF_FF00,  32'h0000_0404,  4'b0111, 32'hFFFF_FFF0,  1'b0, "SRA shamt mask (0x404->4)");

        // SLT (4'b1000) - signed comparison
        check_alu(32'hFFFF_FFFF,  32'd1,          4'b1000, 32'd1,          1'b0, "SLT -1 < 1");
        check_alu(32'd1,          32'hFFFF_FFFF,  4'b1000, 32'd0,          1'b1, "SLT 1 < -1 false");
        check_alu(32'h8000_0000,  32'h7FFF_FFFF,  4'b1000, 32'd1,          1'b0, "SLT INT_MIN < INT_MAX");
        check_alu(32'd5,          32'd5,          4'b1000, 32'd0,          1'b1, "SLT equal false");

        // SLTU (4'b1001) - unsigned comparison
        check_alu(32'hFFFF_FFFF,  32'd1,          4'b1001, 32'd0,          1'b1, "SLTU 0xFFFFFFFF < 1 false");
        check_alu(32'd1,          32'hFFFF_FFFF,  4'b1001, 32'd1,          1'b0, "SLTU 1 < 0xFFFFFFFF true");
        check_alu(32'h7FFF_FFFF,  32'h8000_0000,  4'b1001, 32'd1,          1'b0, "SLTU 0x7FFFFFFF < 0x80000000");
        check_alu(32'd0,          32'd0,          4'b1001, 32'd0,          1'b1, "SLTU 0 < 0 false");

        // Default / unused ctrl
        check_alu(32'h1234_5678,  32'h8765_4321,  4'b1111, 32'd0,          1'b1, "Default alu_ctrl");

        if (err_cnt == 0) begin
            $display("PASS: tb_alu (all 30 checks passed)");
        end else begin
            $display("FAIL: tb_alu (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

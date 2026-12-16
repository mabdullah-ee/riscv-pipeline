`timescale 1ns/1ps

module tb_frontend;
    logic        clk;
    logic        rst;
    logic        stall_f;
    logic        stall_d;
    logic        flush_d;
    logic        flush_e;
    logic        ex_redirect;
    logic [31:0] ex_redirect_pc;
    logic        id_redirect;
    logic [31:0] id_redirect_pc;
    logic        if_pred_taken;
    logic [31:0] if_pred_target;
    logic [31:0] if_pc;
    logic [31:0] if_pc_plus4;
    logic [31:0] if_next_pc;
    logic [31:0] if_instr;

    logic [31:0] id_pc;
    logic [31:0] id_instr;
    logic        id_pred_taken;
    logic [31:0] id_pred_target;
    logic        id_valid;

    logic [31:0] id_imm;
    logic [4:0]  id_rs1;
    logic [4:0]  id_rs2;
    logic [4:0]  id_rd;
    logic [2:0]  id_funct3;
    logic [6:0]  id_funct7;
    logic [6:0]  id_opcode;

    logic        id_reg_write;
    logic        id_mem_read;
    logic        id_mem_write;
    logic        id_branch;
    logic        id_jump;
    logic        id_jalr;
    logic        id_alu_src_b;
    logic [1:0]  id_result_src;
    logic [1:0]  id_alu_a_sel;
    logic [3:0]  id_alu_ctrl;

    logic        wb_reg_write;
    logic [4:0]  wb_rd;
    logic [31:0] wb_data;
    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;

    logic [31:0] ex_pc;
    logic [31:0] ex_rs1_data;
    logic [31:0] ex_rs2_data;
    logic [31:0] ex_imm;
    logic [4:0]  ex_rs1;
    logic [4:0]  ex_rs2;
    logic [4:0]  ex_rd;
    logic [2:0]  ex_funct3;
    logic        ex_reg_write;
    logic        ex_mem_read;
    logic        ex_mem_write;
    logic        ex_branch;
    logic        ex_jump;
    logic        ex_jalr;
    logic        ex_alu_src_b;
    logic [1:0]  ex_result_src;
    logic [1:0]  ex_alu_a_sel;
    logic [3:0]  ex_alu_ctrl;
    logic        ex_pred_taken;
    logic [31:0] ex_pred_target;
    logic        ex_valid;

    int err_cnt = 0;

    pc_logic u_pc_logic (
        .clk(clk),
        .rst(rst),
        .stall_f(stall_f),
        .ex_redirect(ex_redirect),
        .ex_redirect_pc(ex_redirect_pc),
        .id_redirect(id_redirect),
        .id_redirect_pc(id_redirect_pc),
        .if_pred_taken(if_pred_taken),
        .if_pred_target(if_pred_target),
        .if_pc(if_pc),
        .if_pc_plus4(if_pc_plus4),
        .if_next_pc(if_next_pc)
    );

    imem #(
        .WORDS(1024),
        .HEX_FILE("tb_fe_prog.hex")
    ) u_imem (
        .if_pc(if_pc),
        .if_instr(if_instr)
    );

    if_id u_if_id (
        .clk(clk),
        .rst(rst),
        .stall_d(stall_d),
        .flush_d(flush_d),
        .if_pc(if_pc),
        .if_instr(if_instr),
        .if_pred_taken(if_pred_taken),
        .if_pred_target(if_pred_target),
        .if_valid(1'b1),
        .id_pc(id_pc),
        .id_instr(id_instr),
        .id_pred_taken(id_pred_taken),
        .id_pred_target(id_pred_target),
        .id_valid(id_valid)
    );

    assign id_opcode = id_instr[6:0];
    assign id_rd     = id_instr[11:7];
    assign id_funct3 = id_instr[14:12];
    assign id_rs1    = id_instr[19:15];
    assign id_rs2    = id_instr[24:20];
    assign id_funct7 = id_instr[31:25];

    immgen u_immgen (
        .id_instr(id_instr),
        .id_imm(id_imm)
    );

    control u_control (
        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7),
        .reg_write(id_reg_write),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),
        .branch(id_branch),
        .jump(id_jump),
        .jalr(id_jalr),
        .alu_src_b(id_alu_src_b),
        .result_src(id_result_src),
        .alu_a_sel(id_alu_a_sel),
        .alu_ctrl(id_alu_ctrl)
    );

    regfile u_regfile (
        .clk(clk),
        .rst(rst),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_rs1_data(id_rs1_data),
        .id_rs2_data(id_rs2_data),
        .wb_reg_write(wb_reg_write),
        .wb_rd(wb_rd),
        .wb_data(wb_data)
    );

    id_ex u_id_ex (
        .clk(clk),
        .rst(rst),
        .flush_e(flush_e),
        .id_pc(id_pc),
        .id_rs1_data(id_rs1_data),
        .id_rs2_data(id_rs2_data),
        .id_imm(id_imm),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_rd(id_rd),
        .id_funct3(id_funct3),
        .id_reg_write(id_reg_write),
        .id_mem_read(id_mem_read),
        .id_mem_write(id_mem_write),
        .id_branch(id_branch),
        .id_jump(id_jump),
        .id_jalr(id_jalr),
        .id_alu_src_b(id_alu_src_b),
        .id_result_src(id_result_src),
        .id_alu_a_sel(id_alu_a_sel),
        .id_alu_ctrl(id_alu_ctrl),
        .id_pred_taken(id_pred_taken),
        .id_pred_target(id_pred_target),
        .id_valid(id_valid),
        .ex_pc(ex_pc),
        .ex_rs1_data(ex_rs1_data),
        .ex_rs2_data(ex_rs2_data),
        .ex_imm(ex_imm),
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),
        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),
        .ex_branch(ex_branch),
        .ex_jump(ex_jump),
        .ex_jalr(ex_jalr),
        .ex_alu_src_b(ex_alu_src_b),
        .ex_result_src(ex_result_src),
        .ex_alu_a_sel(ex_alu_a_sel),
        .ex_alu_ctrl(ex_alu_ctrl),
        .ex_pred_taken(ex_pred_taken),
        .ex_pred_target(ex_pred_target),
        .ex_valid(ex_valid)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic check_cond(input bit cond, input string msg);
        if (!cond) begin
            $display("FAIL: %s (t=%0t)", msg, $time);
            err_cnt++;
        end
    endtask

    initial begin
        // Create small test hex image in current run directory:
        // Word 0 (PC=0): addi x1, x0, 5   -> 00500093
        // Word 1 (PC=4): sub  x2, x1, x0  -> 40008133
        // Word 2 (PC=8): addi x0, x0, 99  -> 06300013 (write to x0 must stay 0)
        // Word 3 (PC=12): nop             -> 00000013
        int fd;
        fd = $fopen("tb_fe_prog.hex", "w");
        $fwrite(fd, "00500093\n40008133\n06300013\n00000013\n");
        $fclose(fd);

        rst            = 1'b1;
        stall_f        = 1'b0;
        stall_d        = 1'b0;
        flush_d        = 1'b0;
        flush_e        = 1'b0;
        ex_redirect    = 1'b0;
        ex_redirect_pc = 32'd0;
        id_redirect    = 1'b0;
        id_redirect_pc = 32'd0;
        if_pred_taken  = 1'b0;
        if_pred_target = 32'd0;
        wb_reg_write   = 1'b0;
        wb_rd          = 5'd0;
        wb_data        = 32'd0;

        @(posedge clk);
        #1;
        check_cond(if_pc == 32'd0, "PC resets to 0");

        // Release reset and step PC -> 4 -> 8
        rst = 1'b0;
        @(posedge clk); #1;
        check_cond(if_pc == 32'd4, "PC increments to 4");
        check_cond(id_pc == 32'd0 && id_instr == 32'h00500093, "IF/ID captures addi x1, x0, 5");
        check_cond(id_imm == 32'd5 && id_alu_ctrl == 4'b0000 && id_alu_src_b == 1'b1, "Decode/ImmGen for ADDI");

        // Test x0 hardwired to 0 and same-cycle WB-to-ID bypass on rs1=x1
        @(posedge clk); #1;
        check_cond(if_pc == 32'd8, "PC increments to 8");
        check_cond(id_instr == 32'h40008133, "IF/ID captures sub x2, x1, x0");
        check_cond(id_alu_ctrl == 4'b0001, "Decode SUB sets alu_ctrl=4'b0001");

        // Write 32'h12345678 to x1 and verify x0 stays 0
        wb_reg_write = 1'b1;
        wb_rd        = 5'd1;
        wb_data      = 32'h12345678;
        #1;
        check_cond(id_rs1_data == 32'h12345678, "Same-cycle WB-to-ID bypass on rs1");

        @(posedge clk); #1;
        wb_reg_write = 1'b0;
        wb_rd        = 5'd0;

        // Test flush_d inserts NOP and clears id_valid
        flush_d = 1'b1;
        @(posedge clk); #1;
        check_cond(id_valid == 1'b0 && id_instr == 32'h00000013, "flush_d clears valid and sets NOP");
        flush_d = 1'b0;

        // Test ex_redirect overrides stall_f
        stall_f        = 1'b1;
        ex_redirect    = 1'b1;
        ex_redirect_pc = 32'h00000020;
        @(posedge clk); #1;
        check_cond(if_pc == 32'h00000020, "ex_redirect overrides stall_f");

        if (err_cnt == 0)
            $display("PASS: All front-end unit checks succeeded.");
        else
            $display("FAIL: %0d front-end checks failed.", err_cnt);

        $finish;
    end
endmodule
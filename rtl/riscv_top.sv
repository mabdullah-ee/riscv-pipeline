module riscv_top #(
    parameter int IMEM_WORDS = 1024,
    parameter int DMEM_WORDS = 1024,
    parameter string HEX_FILE = "program.hex"
) (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] debug_pc,
    output logic        halt_flag
);
    // -------------------------------------------------------------------------
    // IF Stage Signals
    // -------------------------------------------------------------------------
    logic        stall_f;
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
    logic        if_valid;

    // Tie off prediction & redirect for pure Sync 1 baseline bring-up
    assign stall_f        = 1'b0;
    assign ex_redirect    = 1'b0;
    assign ex_redirect_pc = 32'd0;
    assign id_redirect    = 1'b0;
    assign id_redirect_pc = 32'd0;
    assign if_pred_taken  = 1'b0;
    assign if_pred_target = 32'd0;
    assign if_valid       = 1'b1;
    assign debug_pc       = if_pc;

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
        .WORDS(IMEM_WORDS),
        .HEX_FILE(HEX_FILE)
    ) u_imem (
        .if_pc(if_pc),
        .if_instr(if_instr)
    );

    // -------------------------------------------------------------------------
    // IF/ID Pipeline Register
    // -------------------------------------------------------------------------
    logic        stall_d;
    logic        flush_d;
    logic [31:0] id_pc;
    logic [31:0] id_instr;
    logic        id_pred_taken;
    logic [31:0] id_pred_target;
    logic        id_valid;

    assign stall_d = 1'b0;
    assign flush_d = 1'b0;

    if_id u_if_id (
        .clk(clk),
        .rst(rst),
        .stall_d(stall_d),
        .flush_d(flush_d),
        .if_pc(if_pc),
        .if_instr(if_instr),
        .if_pred_taken(if_pred_taken),
        .if_pred_target(if_pred_target),
        .if_valid(if_valid),
        .id_pc(id_pc),
        .id_instr(id_instr),
        .id_pred_taken(id_pred_taken),
        .id_pred_target(id_pred_target),
        .id_valid(id_valid)
    );

    // -------------------------------------------------------------------------
    // ID Stage Signals
    // -------------------------------------------------------------------------
    logic [6:0]  id_opcode;
    logic [4:0]  id_rd;
    logic [2:0]  id_funct3;
    logic [4:0]  id_rs1;
    logic [4:0]  id_rs2;
    logic [6:0]  id_funct7;
    logic [31:0] id_imm;
    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;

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

    // WB -> ID feedback signals
    logic        wb_reg_write;
    logic [4:0]  wb_rd;
    logic [31:0] wb_data;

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

    // -------------------------------------------------------------------------
    // ID/EX Pipeline Register
    // -------------------------------------------------------------------------
    logic        flush_e;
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

    assign flush_e = 1'b0;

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

    // -------------------------------------------------------------------------
    // EX Stage (ALU & Operand Muxes for Baseline Datapath)
    // -------------------------------------------------------------------------
    logic [31:0] ex_alu_a;
    logic [31:0] ex_alu_b;
    logic [31:0] ex_alu_result;
    logic [31:0] ex_pc_plus4;

    assign ex_pc_plus4 = ex_pc + 32'd4;

    always_comb begin
        unique case (ex_alu_a_sel)
            2'b00:   ex_alu_a = ex_rs1_data;
            2'b01:   ex_alu_a = ex_pc;
            2'b10:   ex_alu_a = 32'd0;
            default: ex_alu_a = ex_rs1_data;
        endcase
    end

    assign ex_alu_b = ex_alu_src_b ? ex_imm : ex_rs2_data;

    alu u_alu (
        .a(ex_alu_a),
        .b(ex_alu_b),
        .alu_ctrl(ex_alu_ctrl),
        .result(ex_alu_result)
    );

    // -------------------------------------------------------------------------
    // EX/MEM Pipeline Register
    // -------------------------------------------------------------------------
    logic [31:0] ex_mem_alu_result;
    logic [31:0] ex_mem_store_data;
    logic [31:0] ex_mem_pc_plus4;
    logic [4:0]  ex_mem_rd;
    logic [2:0]  ex_mem_funct3;
    logic        ex_mem_reg_write;
    logic        ex_mem_mem_read;
    logic        ex_mem_mem_write;
    logic [1:0]  ex_mem_result_src;
    logic        ex_mem_valid;

    ex_mem u_ex_mem (
        .clk(clk),
        .rst(rst),
        .ex_alu_result(ex_alu_result),
        .ex_store_data(ex_rs2_data),
        .ex_pc_plus4(ex_pc_plus4),
        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),
        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),
        .ex_result_src(ex_result_src),
        .ex_valid(ex_valid),
        .mem_alu_result(ex_mem_alu_result),
        .mem_store_data(ex_mem_store_data),
        .mem_pc_plus4(ex_mem_pc_plus4),
        .mem_rd(ex_mem_rd),
        .mem_funct3(ex_mem_funct3),
        .mem_reg_write(ex_mem_reg_write),
        .mem_mem_read(ex_mem_mem_read),
        .mem_mem_write(ex_mem_mem_write),
        .mem_result_src(ex_mem_result_src),
        .mem_valid(ex_mem_valid)
    );

    // -------------------------------------------------------------------------
    // MEM Stage (Data Memory & Halt Address Detection)
    // -------------------------------------------------------------------------
    logic [31:0] mem_read_data;

    dmem #(
        .WORDS(DMEM_WORDS)
    ) u_dmem (
        .clk(clk),
        .rst(rst),
        .mem_read(ex_mem_mem_read),
        .mem_write(ex_mem_mem_write),
        .addr(ex_mem_alu_result),
        .write_data(ex_mem_store_data),
        .read_data(mem_read_data)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            halt_flag <= 1'b0;
        end else if (ex_mem_valid && ex_mem_mem_write && (ex_mem_alu_result == 32'h000007FC) && (ex_mem_store_data == 32'd1)) begin
            halt_flag <= 1'b1;
        end
    end

    // -------------------------------------------------------------------------
    // MEM/WB Pipeline Register & Write-Back Mux
    // -------------------------------------------------------------------------
    logic [31:0] mem_wb_read_data;
    logic [31:0] mem_wb_alu_result;
    logic [31:0] mem_wb_pc_plus4;
    logic [4:0]  mem_wb_rd;
    logic        mem_wb_reg_write;
    logic [1:0]  mem_wb_result_src;
    logic        mem_wb_valid;

    mem_wb u_mem_wb (
        .clk(clk),
        .rst(rst),
        .mem_read_data(mem_read_data),
        .mem_alu_result(ex_mem_alu_result),
        .mem_pc_plus4(ex_mem_pc_plus4),
        .mem_rd(ex_mem_rd),
        .mem_reg_write(ex_mem_reg_write),
        .mem_result_src(ex_mem_result_src),
        .mem_valid(ex_mem_valid),
        .wb_read_data(mem_wb_read_data),
        .wb_alu_result(mem_wb_alu_result),
        .wb_pc_plus4(mem_wb_pc_plus4),
        .wb_rd(mem_wb_rd),
        .wb_reg_write(mem_wb_reg_write),
        .wb_result_src(mem_wb_result_src),
        .wb_valid(mem_wb_valid)
    );

    always_comb begin
        unique case (mem_wb_result_src)
            2'b00:   wb_data = mem_wb_alu_result;
            2'b01:   wb_data = mem_wb_read_data;
            2'b10:   wb_data = mem_wb_pc_plus4;
            default: wb_data = mem_wb_alu_result;
        endcase
    end

    assign wb_reg_write = mem_wb_reg_write && mem_wb_valid;
    assign wb_rd        = mem_wb_rd;
endmodule
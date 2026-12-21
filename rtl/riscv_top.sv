module riscv_top #(
    parameter logic [1:0] BP_MODE = 2'd0,
    parameter string HEX_FILE = "program.hex"
) (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] dbg_pc,
    output logic [31:0] dbg_instr,
    output logic        halt_flag
);
    localparam int IMEM_WORDS = 1024;
    localparam int DMEM_WORDS = 1024;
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
    logic        upd_en;
    logic [31:0] upd_pc;
    logic        upd_taken;
    logic [31:0] upd_target;

    assign if_valid  = 1'b1;
    assign dbg_pc    = if_pc;
    assign dbg_instr = if_instr;

    branch_predictor #(
        .BP_MODE(BP_MODE),
        .IDX(5)
    ) u_branch_predictor (
        .clk(clk),
        .rst(rst),
        .if_pc(if_pc),
        .if_pred_taken(if_pred_taken),
        .if_pred_target(if_pred_target),
        .upd_en(upd_en),
        .upd_pc(upd_pc),
        .upd_taken(upd_taken),
        .upd_target(upd_target)
    );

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

    // Static BTFN prediction in ID stage (BP_MODE == 2'd1)
    logic        id_btfn_taken;
    logic        id_pred_taken_next;
    logic [31:0] id_pred_target_next;

    assign id_btfn_taken       = (BP_MODE == 2'd1) && id_valid && id_branch && id_imm[31];
    assign id_redirect         = id_btfn_taken;
    assign id_redirect_pc      = id_pc + id_imm;
    assign id_pred_taken_next  = (BP_MODE == 2'd1) ? id_btfn_taken  : id_pred_taken;
    assign id_pred_target_next = (BP_MODE == 2'd1) ? id_redirect_pc : id_pred_target;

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
        .id_pred_taken(id_pred_taken_next),
        .id_pred_target(id_pred_target_next),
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
    // EX Stage (Forwarding, ALU, Branch Comparator, Control-Flow Redirect, Hazard Unit)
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

    logic [1:0]  fwd_a;
    logic [1:0]  fwd_b;
    logic [31:0] mem_fwd_data;
    logic [31:0] a_fwd;
    logic [31:0] b_fwd;
    logic [31:0] ex_alu_a;
    logic [31:0] ex_alu_b;
    logic [31:0] ex_alu_result;
    logic        ex_zero_flag;
    logic        ex_cmp_taken;
    logic [31:0] ex_pc_plus4;
    logic [31:0] ex_branch_target;
    logic [31:0] ex_jalr_target;
    logic [31:0] ex_actual_target;
    logic        ex_actual_taken;
    logic [31:0] ex_actual_next;
    logic [31:0] ex_pred_next;

    // Forward PC+4 when EX/MEM holds a JAL/JALR link write-back
    assign mem_fwd_data = (ex_mem_result_src == 2'b10) ? ex_mem_pc_plus4 : ex_mem_alu_result;

    forwarding_unit u_forwarding_unit (
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .mem_rd(ex_mem_rd),
        .wb_rd(wb_rd),
        .mem_reg_write(ex_mem_reg_write && ex_mem_valid),
        .wb_reg_write(wb_reg_write),
        .fwd_a(fwd_a),
        .fwd_b(fwd_b)
    );

    always_comb begin
        case (fwd_a)
            2'b10:   a_fwd = mem_fwd_data;
            2'b01:   a_fwd = wb_data;
            default: a_fwd = ex_rs1_data;
        endcase

        case (fwd_b)
            2'b10:   b_fwd = mem_fwd_data;
            2'b01:   b_fwd = wb_data;
            default: b_fwd = ex_rs2_data;
        endcase
    end

    always_comb begin
        case (ex_alu_a_sel)
            2'b00:   ex_alu_a = a_fwd;
            2'b01:   ex_alu_a = ex_pc;
            2'b10:   ex_alu_a = 32'd0;
            default: ex_alu_a = a_fwd;
        endcase
    end

    assign ex_alu_b = ex_alu_src_b ? ex_imm : b_fwd;

    alu u_alu (
        .alu_a(ex_alu_a),
        .alu_b(ex_alu_b),
        .alu_ctrl(ex_alu_ctrl),
        .alu_result(ex_alu_result),
        .zero_flag(ex_zero_flag)
    );

    branch_cmp u_branch_cmp (
        .cmp_a(a_fwd),
        .cmp_b(b_fwd),
        .funct3(ex_funct3),
        .cmp_taken(ex_cmp_taken)
    );

    // Control-flow resolution & misprediction redirect (Spec Section 5.4)
    assign ex_pc_plus4      = ex_pc + 32'd4;
    assign ex_branch_target = ex_pc + ex_imm;
    assign ex_jalr_target   = (a_fwd + ex_imm) & ~32'd1;
    assign ex_actual_target = ex_jalr ? ex_jalr_target : ex_branch_target;
    assign ex_actual_taken  = ex_jump || ex_jalr || (ex_branch && ex_cmp_taken);
    assign ex_actual_next   = ex_actual_taken ? ex_actual_target : ex_pc_plus4;
    assign ex_pred_next     = ex_pred_taken ? ex_pred_target : ex_pc_plus4;

    assign ex_redirect      = ex_valid && ((ex_branch || ex_jump || ex_jalr)
                                           ? (ex_actual_next != ex_pred_next)
                                           : ex_pred_taken);
    assign ex_redirect_pc   = ex_actual_next;

    // Conditional branch resolution update for dynamic BHT + BTB training (Mode 2)
    assign upd_en           = ex_valid && ex_branch;
    assign upd_pc           = ex_pc;
    assign upd_taken        = ex_actual_taken;
    assign upd_target       = ex_branch_target;

    // Spec Section 5.3 optional refinement: suppress false load-use stalls when ID opcode
    // does not consume rs1 (LUI/AUIPC/JAL) or rs2 (non-R/S/B instructions)
    logic id_uses_rs1;
    logic id_uses_rs2;

    assign id_uses_rs1 = (id_opcode != 7'b0110111) && (id_opcode != 7'b0010111) && (id_opcode != 7'b1101111);
    assign id_uses_rs2 = (id_opcode == 7'b0110011) || (id_opcode == 7'b0100011) || (id_opcode == 7'b1100011);

    // Load-use stall and control-flow flush arbitration (Spec Section 5.3)
    hazard_unit u_hazard_unit (
        .id_rs1(id_uses_rs1 ? id_rs1 : 5'd0),
        .id_rs2(id_uses_rs2 ? id_rs2 : 5'd0),
        .ex_rd(ex_rd),
        .ex_mem_read(ex_mem_read && ex_valid),
        .ex_redirect(ex_redirect),
        .id_redirect(id_redirect),
        .stall_f(stall_f),
        .stall_d(stall_d),
        .flush_d(flush_d),
        .flush_e(flush_e)
    );

    // -------------------------------------------------------------------------
    // EX/MEM Pipeline Register
    // -------------------------------------------------------------------------
    ex_mem u_ex_mem (
        .clk(clk),
        .rst(rst),
        .flush_m(1'b0),
        .ex_alu_result(ex_alu_result),
        .ex_store_data(b_fwd),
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
        .mem_read(ex_mem_mem_read && ex_mem_valid),
        .mem_write(ex_mem_mem_write && ex_mem_valid),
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
        case (mem_wb_result_src)
            2'b00:   wb_data = mem_wb_alu_result;
            2'b01:   wb_data = mem_wb_read_data;
            2'b10:   wb_data = mem_wb_pc_plus4;
            default: wb_data = mem_wb_alu_result;
        endcase
    end

    assign wb_reg_write = mem_wb_reg_write && mem_wb_valid;
    assign wb_rd        = mem_wb_rd;
endmodule
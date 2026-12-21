`timescale 1ns/1ps

// Standalone Back-End & Full-Pipeline Integration Verification Testbench.
// Connects Person A's existing unmodified Front-End RTL modules (pc_logic, imem,
// if_id, immgen, control, regfile, id_ex) with ALL 7 of Person B's Back-End RTL
// modules (alu, branch_cmp, dmem, ex_mem, mem_wb, forwarding_unit, hazard_unit),
// plus full EX-stage forwarding/branch-redirect logic and behavioral BP_MODE 0/1/2
// predictor support so T3, T6, T7, and T10 can be verified end-to-end before
// Person A updates rtl/riscv_top.sv and adds rtl/branch_predictor.sv.
`ifndef BP_MODE
`define BP_MODE 2'd0
`endif
`ifndef HEX_FILE
`define HEX_FILE "program.hex"
`endif
`ifndef MAX_CYCLES
`define MAX_CYCLES 50000
`endif

module tb_backend_integration;
    localparam logic [1:0] BP_MODE_CFG    = `BP_MODE;
    localparam int         MAX_CYCLES_DEF = `MAX_CYCLES;
    localparam int         BP_IDX         = 5;
    localparam int BP_ENTRIES = (1 << BP_IDX);

    logic        clk;
    logic        rst;
    logic        halt_flag;

    // -------------------------------------------------------------------------
    // IF Stage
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

    assign if_valid = 1'b1;

    // Behavioral Reference Branch Predictor (Spec Section 4.4: 2-bit BHT + full-PC-tag BTB)
    logic [1:0]  bht     [0:BP_ENTRIES-1];
    logic        btb_v   [0:BP_ENTRIES-1];
    logic [31:0] btb_tag [0:BP_ENTRIES-1];
    logic [31:0] btb_tgt [0:BP_ENTRIES-1];

    logic [BP_IDX-1:0] bp_ri;
    logic [BP_IDX-1:0] bp_wi;
    logic              bp_btb_hit;
    logic [1:0]        bp_bht_rd;
    logic [31:0]       bp_btb_tgt_rd;
    logic              upd_en;
    logic [31:0]       upd_pc;
    logic              upd_taken;
    logic [31:0]       upd_target;
    integer            bp_i;

    assign bp_ri          = if_pc[BP_IDX+1:2];
    assign bp_wi          = upd_pc[BP_IDX+1:2];
    assign bp_btb_hit     = btb_v[bp_ri] && (btb_tag[bp_ri] == if_pc);
    assign bp_bht_rd      = bht[bp_ri];
    assign bp_btb_tgt_rd  = btb_tgt[bp_ri];

    assign if_pred_taken  = (BP_MODE_CFG == 2'd2) && bp_btb_hit && bp_bht_rd[1];
    assign if_pred_target = (BP_MODE_CFG == 2'd2) ? bp_btb_tgt_rd : 32'd0;

    always_ff @(posedge clk) begin
        if (rst) begin
            for (bp_i = 0; bp_i < BP_ENTRIES; bp_i = bp_i + 1) begin
                bht[bp_i]     <= 2'b01; // Weakly Not-Taken on reset
                btb_v[bp_i]   <= 1'b0;
                btb_tag[bp_i] <= 32'd0;
                btb_tgt[bp_i] <= 32'd0;
            end
        end else if ((BP_MODE_CFG == 2'd2) && upd_en) begin
            btb_v[bp_wi]   <= 1'b1;
            btb_tag[bp_wi] <= upd_pc;
            btb_tgt[bp_wi] <= upd_target;
            if (upd_taken) begin
                if (bht[bp_wi] != 2'b11) begin
                    bht[bp_wi] <= bht[bp_wi] + 2'b01;
                end
            end else begin
                if (bht[bp_wi] != 2'b00) begin
                    bht[bp_wi] <= bht[bp_wi] - 2'b01;
                end
            end
        end
    end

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
        .HEX_FILE(`HEX_FILE)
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
    // ID Stage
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

    assign id_btfn_taken       = (BP_MODE_CFG == 2'd1) && id_valid && id_branch && id_imm[31];
    assign id_redirect         = id_btfn_taken; // hazard_unit masks flush_d with !load_use; pc_logic masks with !stall_f & !ex_redirect
    assign id_redirect_pc      = id_pc + id_imm;
    assign id_pred_taken_next  = (BP_MODE_CFG == 2'd1) ? id_btfn_taken  : id_pred_taken;
    assign id_pred_target_next = (BP_MODE_CFG == 2'd1) ? id_redirect_pc : id_pred_target;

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
    // EX Stage (Back-End: Forwarding, ALU, Branch Comparator, Redirect/Update)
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

    // Critical: mux PC+4 when EX/MEM holds JAL/JALR link value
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

    // Control-flow resolution & redirect logic (Spec Section 5.4)
    assign ex_pc_plus4      = ex_pc + 32'd4;
    assign ex_branch_target = ex_pc + ex_imm;
    assign ex_jalr_target   = (a_fwd + ex_imm) & ~32'd1;
    assign ex_actual_target = ex_jalr ? ex_jalr_target : ex_branch_target;
    assign ex_actual_taken  = ex_jump || ex_jalr || (ex_branch && ex_cmp_taken);
    assign ex_actual_next   = ex_actual_taken ? ex_actual_target : ex_pc_plus4;
    assign ex_pred_next     = ex_pred_taken ? ex_pred_target : ex_pc_plus4;

    assign ex_redirect    = ex_valid && ((ex_branch || ex_jump || ex_jalr)
                                         ? (ex_actual_next != ex_pred_next)
                                         : ex_pred_taken);
    assign ex_redirect_pc = ex_actual_next;

    // Predictor training update on conditional branches
    assign upd_en     = ex_valid && ex_branch;
    assign upd_pc     = ex_pc;
    assign upd_taken  = ex_actual_taken;
    assign upd_target = ex_branch_target;

    // Hazard Detection Unit (Spec Section 5.3)
    hazard_unit u_hazard_unit (
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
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
        .ex_store_data(b_fwd), // Forwarded b_fwd, NOT alu_b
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
    // MEM Stage & Halt Detection
    // -------------------------------------------------------------------------
    logic [31:0] mem_read_data;

    dmem #(.WORDS(1024)) u_dmem (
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
        end else if (ex_mem_valid && ex_mem_mem_write &&
                     (ex_mem_alu_result == 32'h0000_07FC) &&
                     (ex_mem_store_data == 32'd1)) begin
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

    // -------------------------------------------------------------------------
    // Simulation Driver, Performance Counters & Self-Checking Harness
    // -------------------------------------------------------------------------
    int cycles;
    int instr_ret;
    int branches;
    int mispredicts;
    int load_use_stalls;

    int max_cycles_cfg;
    int expect_stalls_cfg;
    bit check_stalls_en;
    string exp_file;
    string vcd_file;
    string dump_mem_file;

    int err_cnt;
    bit halted;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        if (!$test$plusargs("NODUMP")) begin
            if (!$value$plusargs("VCD=%s", vcd_file)) begin
                vcd_file = "dump.vcd";
            end
            $dumpfile(vcd_file);
            $dumpvars(0, tb_backend_integration);
        end
    end

    task automatic verify_expected_memory(input string path);
        int fd;
        int rc;
        int checked_cnt;
        logic [31:0] exp_addr;
        logic [31:0] exp_val;
        logic [31:0] got_val;
        string line;
        begin
            fd = $fopen(path, "r");
            if (fd == 0) begin
                $display("FAIL: Unable to open expected memory file: %s", path);
                err_cnt = err_cnt + 1;
                return;
            end
            checked_cnt = 0;
            while (!$feof(fd)) begin
                line = "";
                rc = $fgets(line, fd);
                if (rc > 0) begin
                    if ($sscanf(line, "%h %h", exp_addr, exp_val) == 2) begin
                        got_val = u_dmem.mem[exp_addr[11:2]];
                        if (got_val !== exp_val) begin
                            $display("FAIL: dmem[0x%08h] (word %0d) mismatch: got=0x%08h exp=0x%08h",
                                     exp_addr, exp_addr[11:2], got_val, exp_val);
                            err_cnt = err_cnt + 1;
                        end
                        checked_cnt = checked_cnt + 1;
                    end
                end
            end
            $fclose(fd);
            if (checked_cnt == 0) begin
                $display("FAIL: No expected entries parsed from %s", path);
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    task automatic dump_memory_image(input string path);
        int fd;
        int w;
        begin
            fd = $fopen(path, "w");
            if (fd == 0) begin
                $display("FAIL: Unable to write memory dump file: %s", path);
                err_cnt = err_cnt + 1;
                return;
            end
            for (w = 0; w < 1024; w = w + 1) begin
                $fwrite(fd, "%08x %08x\n", w * 4, u_dmem.mem[w]);
            end
            $fclose(fd);
        end
    endtask

    initial begin
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles_cfg)) begin
            max_cycles_cfg = MAX_CYCLES_DEF;
        end
        check_stalls_en = $value$plusargs("EXPECT_STALLS=%d", expect_stalls_cfg);

        cycles          = 0;
        instr_ret       = 0;
        branches        = 0;
        mispredicts     = 0;
        load_use_stalls = 0;
        err_cnt         = 0;
        halted          = 1'b0;

        rst = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        rst = 1'b0;

        while (!halted && (cycles < max_cycles_cfg)) begin
            @(posedge clk);
            cycles = cycles + 1;

            if (mem_wb_valid === 1'b1) begin
                instr_ret = instr_ret + 1;
            end
            if ((ex_branch === 1'b1) && (ex_valid === 1'b1)) begin
                branches = branches + 1;
            end
            if (ex_redirect === 1'b1) begin
                mispredicts = mispredicts + 1;
            end
            if (stall_f === 1'b1) begin
                load_use_stalls = load_use_stalls + 1;
            end

            #1;
            if ((halt_flag === 1'b1) || (u_dmem.mem[10'h1FF] === 32'd1)) begin
                halted = 1'b1;
            end
        end

        if (!halted) begin
            $display("FAIL: Timeout after %0d cycles waiting for halt write to 0x7FC (HEX=%s, MODE=%0d)",
                     cycles, `HEX_FILE, BP_MODE_CFG);
            $fatal(1);
        end

        $display("MODE=%0d CYCLES=%0d INSTR=%0d CPI=%0.3f BR=%0d MISP=%0d STALL=%0d",
                 BP_MODE_CFG,
                 cycles,
                 instr_ret,
                 (instr_ret > 0) ? (1.0 * cycles / instr_ret) : 0.0,
                 branches,
                 mispredicts,
                 load_use_stalls);

        if (check_stalls_en && (load_use_stalls != expect_stalls_cfg)) begin
            $display("FAIL: load_use_stalls=%0d, expected %0d", load_use_stalls, expect_stalls_cfg);
            err_cnt = err_cnt + 1;
        end

        if ($value$plusargs("EXP=%s", exp_file)) begin
            verify_expected_memory(exp_file);
        end

        if ($value$plusargs("DUMP_MEM=%s", dump_mem_file)) begin
            dump_memory_image(dump_mem_file);
        end

        if (err_cnt == 0) begin
            $display("PASS: %s (BP_MODE=%0d)", `HEX_FILE, BP_MODE_CFG);
        end else begin
            $display("FAIL: %s (BP_MODE=%0d, %0d errors)", `HEX_FILE, BP_MODE_CFG, err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

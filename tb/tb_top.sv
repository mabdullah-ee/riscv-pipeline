`timescale 1ns/1ps

// Self-checking top-level testbench targeting the frozen Section 7 riscv_top contract.
// Supports:
//   - Compile-time macro overrides (works cleanly in iverilog -g2012 and QuestaSim):
//       -DBP_MODE=2'd0|2'd1|2'd2
//       -DHEX_FILE=\"tests/t06_branch.hex\"
//   - Runtime plusargs:
//       +EXP=<expected_mem_file>   (lines of: <byte_addr_hex> <expected_word_hex>)
//       +VCD=<vcd_output_path>     (default: dump.vcd; disable with +NODUMP)
//       +DUMP_MEM=<mem_dump_path>  (dump final dmem words for cross-mode diff)
//       +MAX_CYCLES=<int>          (default: 50000)
//       +EXPECT_STALLS=<int>       (optional exact load_use_stalls assertion)
`ifndef BP_MODE
`define BP_MODE 2'd0
`endif
`ifndef HEX_FILE
`define HEX_FILE "program.hex"
`endif
`ifndef MAX_CYCLES
`define MAX_CYCLES 50000
`endif

module tb_top;
    localparam logic [1:0] BP_MODE_CFG    = `BP_MODE;
    localparam int         MAX_CYCLES_DEF = `MAX_CYCLES;
    logic        clk;
    logic        rst;
    logic [31:0] dbg_pc;
    logic [31:0] dbg_instr;
    logic        halt_flag;

    // Performance counters (Spec Section 5.4)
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
    int dmem_checked;
    int reg_checked;
    bit halted;

    riscv_top #(
        .BP_MODE(BP_MODE_CFG),
        .HEX_FILE(`HEX_FILE)
    ) u_dut (
        .clk(clk),
        .rst(rst),
        .dbg_pc(dbg_pc),
        .dbg_instr(dbg_instr),
        .halt_flag(halt_flag)
    );

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // VCD waveform dump setup
    initial begin
        if (!$test$plusargs("NODUMP")) begin
            if (!$value$plusargs("VCD=%s", vcd_file)) begin
                vcd_file = "dump.vcd";
            end
            $dumpfile(vcd_file);
            $dumpvars(0);
        end
    end

    // Verify expected data memory and register file entries from file
    // Supported line formats:
    //   <byte_addr_hex> <expected_word_hex>  -> checks dmem[byte_addr[11:2]]
    //   x<reg_dec>      <expected_word_hex>  -> checks regfile x<reg_dec>
    task automatic verify_expected_memory(input string path);
        int fd;
        int rc;
        int line_num;
        int checked_cnt;
        int exp_reg;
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

            line_num    = 0;
            checked_cnt = 0;
            while (!$feof(fd)) begin
                line = "";
                rc = $fgets(line, fd);
                line_num = line_num + 1;
                if (rc > 0) begin
                    if ($sscanf(line, "x%d %h", exp_reg, exp_val) == 2) begin
                        if ((exp_reg < 0) || (exp_reg > 31)) begin
                            $display("FAIL: invalid register index x%0d on line %0d of %s",
                                     exp_reg, line_num, path);
                            err_cnt = err_cnt + 1;
                        end else begin
                            got_val = (exp_reg == 0) ? 32'd0 : u_dut.u_regfile.regs[exp_reg];
                            if ((exp_reg == 0) && (u_dut.u_regfile.regs[0] !== 32'd0)) begin
                                $display("FAIL: regfile[0] corrupted: got=0x%08h exp=0x00000000",
                                         u_dut.u_regfile.regs[0]);
                                err_cnt = err_cnt + 1;
                            end else if (got_val !== exp_val) begin
                                $display("FAIL: reg x%0d mismatch: got=0x%08h exp=0x%08h",
                                         exp_reg, got_val, exp_val);
                                err_cnt = err_cnt + 1;
                            end
                            checked_cnt = checked_cnt + 1;
                            reg_checked = reg_checked + 1;
                        end
                    end else if ($sscanf(line, "%h %h", exp_addr, exp_val) == 2) begin
                        got_val = u_dut.u_dmem.mem[exp_addr[11:2]];
                        if (got_val !== exp_val) begin
                            $display("FAIL: dmem[0x%08h] (word %0d) mismatch: got=0x%08h exp=0x%08h",
                                     exp_addr, exp_addr[11:2], got_val, exp_val);
                            err_cnt = err_cnt + 1;
                        end
                        checked_cnt = checked_cnt + 1;
                        dmem_checked = dmem_checked + 1;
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

    // Dump entire data memory image (excluding halt flag word 0x7FC optional) for cross-mode comparison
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
                $fwrite(fd, "%08x %08x\n", w * 4, u_dut.u_dmem.mem[w]);
            end
            for (w = 0; w < 32; w = w + 1) begin
                $fwrite(fd, "x%02d %08x\n", w, (w == 0) ? 32'd0 : u_dut.u_regfile.regs[w]);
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
        dmem_checked    = 0;
        reg_checked     = 0;
        halted          = 1'b0;

        // Synchronous active-high reset for 2 clock cycles
        rst = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        rst = 1'b0;

        // Main execution loop: sample stage state on each rising edge until halt at 0x7FC
        while (!halted && (cycles < max_cycles_cfg)) begin
            @(posedge clk);
            cycles = cycles + 1;

            if (u_dut.u_mem_wb.wb_valid === 1'b1) begin
                instr_ret = instr_ret + 1;
            end
            if ((u_dut.u_id_ex.ex_branch === 1'b1) && (u_dut.u_id_ex.ex_valid === 1'b1)) begin
                branches = branches + 1;
            end
            if (u_dut.ex_redirect === 1'b1) begin
                mispredicts = mispredicts + 1;
            end
            if (u_dut.stall_f === 1'b1) begin
                load_use_stalls = load_use_stalls + 1;
            end

            #1;
            if ((halt_flag === 1'b1) || (u_dut.u_dmem.mem[10'h1FF] === 32'd1)) begin
                halted = 1'b1;
            end
        end

        if (!halted) begin
            $display("FAIL: Timeout after %0d cycles waiting for halt write to 0x7FC (HEX=%s, MODE=%0d)",
                     cycles, `HEX_FILE, BP_MODE_CFG);
            $fatal(1);
        end

        // Emit single parseable performance summary line (Spec Section 5.4)
        $display("MODE=%0d CYCLES=%0d INSTR=%0d CPI=%0.3f BR=%0d MISP=%0d STALL=%0d",
                 BP_MODE_CFG,
                 cycles,
                 instr_ret,
                 (instr_ret > 0) ? (1.0 * cycles / instr_ret) : 0.0,
                 branches,
                 mispredicts,
                 load_use_stalls);

        // Optional exact stall-count assertion (e.g. T3=0 stalls, T5=1 stall)
        if (check_stalls_en && (load_use_stalls != expect_stalls_cfg)) begin
            $display("FAIL: load_use_stalls=%0d, expected %0d", load_use_stalls, expect_stalls_cfg);
            err_cnt = err_cnt + 1;
        end

        // Always verify x0 immutability
        if (u_dut.u_regfile.regs[0] !== 32'd0) begin
            $display("FAIL: regfile[0] non-zero at halt: got=0x%08h", u_dut.u_regfile.regs[0]);
            err_cnt = err_cnt + 1;
        end

        // Optional expected memory/register image verification
        if ($value$plusargs("EXP=%s", exp_file)) begin
            verify_expected_memory(exp_file);
        end

        // Optional memory dump for cross-mode identity check
        if ($value$plusargs("DUMP_MEM=%s", dump_mem_file)) begin
            dump_memory_image(dump_mem_file);
        end

        if (err_cnt == 0) begin
            $display("PASS: %s (BP_MODE=%0d, dmem_checks=%0d, reg_checks=%0d)",
                     `HEX_FILE, BP_MODE_CFG, dmem_checked, reg_checked);
        end else begin
            $display("FAIL: %s (BP_MODE=%0d, %0d errors)", `HEX_FILE, BP_MODE_CFG, err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

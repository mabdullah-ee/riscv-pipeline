`timescale 1ns/1ps

module tb_dmem;
    logic        clk;
    logic        mem_read;
    logic        mem_write;
    logic [31:0] addr;
    logic [31:0] write_data;
    logic [31:0] read_data;

    int err_cnt = 0;

    dmem #(.WORDS(1024)) u_dut (
        .clk(clk),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .addr(addr),
        .write_data(write_data),
        .read_data(read_data)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic check_val(input logic [31:0] got, input logic [31:0] exp, input string label);
        if (got !== exp) begin
            $display("FAIL [%s]: got=0x%08h exp=0x%08h", label, got, exp);
            err_cnt = err_cnt + 1;
        end
    endtask

    initial begin
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        addr       = 32'd0;
        write_data = 32'd0;
        #1;

        // Initial zero check
        mem_read = 1'b1;
        addr     = 32'h0000_0000;
        #1;
        check_val(read_data, 32'd0, "Initial word 0 is 0");

        // Write 0xCAFEBABE to byte addr 0x000 (word 0)
        mem_write  = 1'b1;
        write_data = 32'hCAFE_BABE;
        @(posedge clk);
        #1;
        mem_write = 1'b0;
        check_val(read_data, 32'hCAFE_BABE, "Read back word 0 after sync write");

        // Combinational read gated by mem_read=0
        mem_read = 1'b0;
        #1;
        check_val(read_data, 32'd0, "mem_read=0 returns 0");

        // Write halt word at 0x7FC (word 511) and top word at 0xFFC (word 1023)
        mem_read   = 1'b1;
        mem_write  = 1'b1;
        addr       = 32'h0000_07FC;
        write_data = 32'd1;
        @(posedge clk);
        #1;
        check_val(read_data, 32'd1, "Write/read halt address 0x7FC");

        addr       = 32'h0000_0FFC;
        write_data = 32'hDEAD_BEEF;
        @(posedge clk);
        #1;
        check_val(read_data, 32'hDEAD_BEEF, "Write/read top word 0xFFC");

        // Ensure mem_write=0 does not overwrite word 0
        mem_write  = 1'b0;
        addr       = 32'h0000_0000;
        write_data = 32'h1111_2222;
        @(posedge clk);
        #1;
        check_val(read_data, 32'hCAFE_BABE, "mem_write=0 preserves word 0");

        // Combinational address switch without clock edge
        addr = 32'h0000_07FC;
        #1;
        check_val(read_data, 32'd1, "Combinational switch to 0x7FC");
        addr = 32'h0000_0FFC;
        #1;
        check_val(read_data, 32'hDEAD_BEEF, "Combinational switch to 0xFFC");

        // Word-aligned index ignores addr[1:0]
        addr = 32'h0000_0003;
        #1;
        check_val(read_data, 32'hCAFE_BABE, "Word addressing via addr[11:2]");

        if (err_cnt == 0) begin
            $display("PASS: tb_dmem (all 8 checks passed)");
        end else begin
            $display("FAIL: tb_dmem (%0d failures)", err_cnt);
            $fatal(1);
        end
        $finish;
    end
endmodule

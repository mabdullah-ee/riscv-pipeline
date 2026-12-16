module pc_logic (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall_f,
    input  logic        ex_redirect,
    input  logic [31:0] ex_redirect_pc,
    input  logic        id_redirect,
    input  logic [31:0] id_redirect_pc,
    input  logic        if_pred_taken,
    input  logic [31:0] if_pred_target,
    output logic [31:0] if_pc,
    output logic [31:0] if_pc_plus4,
    output logic [31:0] if_next_pc
);
    logic [31:0] pc_q;

    assign if_pc       = pc_q;
    assign if_pc_plus4 = pc_q + 32'd4;

    always_comb begin
        if (ex_redirect) begin
            if_next_pc = ex_redirect_pc;
        end else if (id_redirect) begin
            if_next_pc = id_redirect_pc;
        end else if (if_pred_taken) begin
            if_next_pc = if_pred_target;
        end else begin
            if_next_pc = if_pc_plus4;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            pc_q <= 32'd0;
        end else if (!stall_f || ex_redirect) begin
            pc_q <= if_next_pc;
        end
    end
endmodule
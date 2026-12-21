module branch_predictor #(
    parameter logic [1:0] BP_MODE = 2'd2,
    parameter int         IDX     = 5
) (
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] if_pc,
    output logic        if_pred_taken,
    output logic [31:0] if_pred_target,
    input  logic        upd_en,
    input  logic [31:0] upd_pc,
    input  logic        upd_taken,
    input  logic [31:0] upd_target
);
    localparam int ENTRIES = (1 << IDX);

    logic [1:0]  bht     [0:ENTRIES-1];
    logic        btb_v   [0:ENTRIES-1];
    logic [31:0] btb_tag [0:ENTRIES-1];
    logic [31:0] btb_tgt [0:ENTRIES-1];

    logic [IDX-1:0] ri;
    logic [IDX-1:0] wi;
    logic           btb_hit;
    logic [1:0]     bht_rd;
    logic [31:0]    btb_tgt_rd;
    integer         i;

    assign ri             = if_pc[IDX+1:2];
    assign wi             = upd_pc[IDX+1:2];
    assign btb_hit        = btb_v[ri] && (btb_tag[ri] == if_pc);
    assign bht_rd         = bht[ri];
    assign btb_tgt_rd     = btb_tgt[ri];

    assign if_pred_taken  = (BP_MODE == 2'd2) && btb_hit && bht_rd[1];
    assign if_pred_target = (BP_MODE == 2'd2) ? btb_tgt_rd : 32'd0;

    always_ff @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < ENTRIES; i = i + 1) begin
                bht[i]     <= 2'b01; // Weakly Not-Taken on reset
                btb_v[i]   <= 1'b0;
                btb_tag[i] <= 32'd0;
                btb_tgt[i] <= 32'd0;
            end
        end else if ((BP_MODE == 2'd2) && upd_en) begin
            btb_v[wi]   <= 1'b1;
            btb_tag[wi] <= upd_pc;
            btb_tgt[wi] <= upd_target;
            case (bht[wi])
                2'b00:   bht[wi] <= upd_taken ? 2'b01 : 2'b00;
                2'b01:   bht[wi] <= upd_taken ? 2'b10 : 2'b00;
                2'b10:   bht[wi] <= upd_taken ? 2'b11 : 2'b01;
                2'b11:   bht[wi] <= upd_taken ? 2'b11 : 2'b10;
                default: bht[wi] <= 2'b01;
            endcase
        end
    end
endmodule

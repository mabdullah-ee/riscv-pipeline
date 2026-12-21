module hazard_unit (
    input  logic [4:0] id_rs1,
    input  logic [4:0] id_rs2,
    input  logic [4:0] ex_rd,
    input  logic       ex_mem_read,
    input  logic       ex_redirect,
    input  logic       id_redirect,
    output logic       stall_f,
    output logic       stall_d,
    output logic       flush_d,
    output logic       flush_e
);
    logic load_use;

    // Load-use hazard: load in EX writes a non-zero rd consumed by ID
    assign load_use = ex_mem_read && (ex_rd != 5'd0) &&
                      ((ex_rd == id_rs1) || (ex_rd == id_rs2));

    // EX-stage misprediction redirect always overrides load-use stall
    assign stall_f  = load_use && !ex_redirect;
    assign stall_d  = load_use && !ex_redirect;

    // Flush IF/ID on EX redirect, or on ID static-BTFN redirect when not stalled
    assign flush_d  = ex_redirect || (id_redirect && !load_use);

    // Inject bubble into ID/EX on EX misprediction redirect or load-use stall
    assign flush_e  = ex_redirect || load_use;
endmodule

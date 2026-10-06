// pc_reg.sv - program counter. Holds its value while stall is asserted.
module pc_reg #(
    parameter logic [31:0] RESET_PC = 32'h0000_0000
) (
    input  logic        clk,
    input  logic        rst,       // synchronous, active high
    input  logic        stall,
    input  logic [31:0] next_pc,
    output logic [31:0] pc
);
  always_ff @(posedge clk) begin
    if (rst)         pc <= RESET_PC;
    else if (!stall) pc <= next_pc;
  end
endmodule

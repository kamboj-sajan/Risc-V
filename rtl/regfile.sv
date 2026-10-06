// regfile.sv - 32 x 32-bit register file, 2 read ports, 1 write port.
// x0 is hard-wired to zero.  A write and a read of the same register in the
// same cycle return the new value (write-through), which removes the
// WB->ID hazard in the pipeline.  The single-cycle core must disable it:
// there the reader and the writer are the *same* instruction, and the bypass
// would form a combinational loop (rdata -> ALU -> wdata -> rdata).
module regfile #(
    parameter bit WRITE_THROUGH = 1'b1
) (
    input  logic        clk,
    input  logic        we,
    input  logic [4:0]  waddr,
    input  logic [31:0] wdata,
    input  logic [4:0]  raddr1,
    input  logic [4:0]  raddr2,
    output logic [31:0] rdata1,
    output logic [31:0] rdata2
);
  logic [31:0] regs [1:31];

  // Registers power up as zero (matches the ISS); no reset network needed.
  initial begin
    for (int i = 1; i < 32; i++) regs[i] = 32'h0;
  end

  always_ff @(posedge clk) begin
    if (we && waddr != 5'd0) regs[waddr] <= wdata;
  end

  assign rdata1 = (raddr1 == 5'd0)                         ? 32'h0 :
                  (WRITE_THROUGH && we && waddr == raddr1) ? wdata : regs[raddr1];
  assign rdata2 = (raddr2 == 5'd0)                         ? 32'h0 :
                  (WRITE_THROUGH && we && waddr == raddr2) ? wdata : regs[raddr2];
endmodule

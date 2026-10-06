// mem_wb_reg.sv - MEM/WB pipeline register.  Also carries the store
// information needed by the commit port (mem_we/addr/lane data/byte mask).
`include "rv32i_defs.svh"
module mem_wb_reg (
    input  logic        clk,
    input  logic        rst,
    input  logic        stall,
    input  logic        flush,
    input  logic        valid_in,
    input  logic [31:0] pc_in,
    input  logic [31:0] instr_in,
    input  logic [4:0]  rd_in,
    input  logic        reg_write_in,
    input  logic        mem_read_in,
    input  logic [31:0] wb_data_in,
    input  logic        mem_write_in,
    input  logic [31:0] mem_addr_in,
    input  logic [31:0] mem_wdata_in,
    input  logic [3:0]  mem_mask_in,
    output logic        valid,
    output logic [31:0] pc,
    output logic [31:0] instr,
    output logic [4:0]  rd,
    output logic        reg_write,
    output logic        mem_read,
    output logic [31:0] wb_data,
    output logic        mem_write,
    output logic [31:0] mem_addr,
    output logic [31:0] mem_wdata,
    output logic [3:0]  mem_mask
);
  always_ff @(posedge clk) begin
    if (rst || flush) begin
      valid <= 1'b0;  pc <= 32'h0;  instr <= `NOP_INSTR;  rd <= 5'd0;
      reg_write <= 1'b0;  mem_read <= 1'b0;  wb_data <= 32'h0;
      mem_write <= 1'b0;  mem_addr <= 32'h0;  mem_wdata <= 32'h0;  mem_mask <= 4'h0;
    end else if (!stall) begin
      valid <= valid_in;  pc <= pc_in;  instr <= instr_in;  rd <= rd_in;
      reg_write <= reg_write_in;  mem_read <= mem_read_in;  wb_data <= wb_data_in;
      mem_write <= mem_write_in;  mem_addr <= mem_addr_in;  mem_wdata <= mem_wdata_in;
      mem_mask <= mem_mask_in;
    end
  end
endmodule

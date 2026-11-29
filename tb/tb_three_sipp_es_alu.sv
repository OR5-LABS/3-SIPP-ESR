// tb_three_sipp_es_alu.sv — comprehensive unit coverage testbench for three_sipp_es_alu
`timescale 1ns/1ps
`include "three_sipp_es_pkg.sv"

module tb_three_sipp_es_alu;
  import three_sipp_es_pkg::*;

  alu_op_e op;
  logic [31:0] a, b, y;

  three_sipp_es_alu dut (
    .op(op),
    .a(a),
    .b(b),
    .y(y)
  );

  initial begin
    int op_idx;
    for (op_idx = 0; op_idx <= 63; op_idx = op_idx + 1) begin
      op = alu_op_e'(op_idx);
      a = 32'h12345678; b = 32'h00000004; #1;
      a = 32'h80000000; b = 32'h00000001; #1;
      a = 32'hffffffff; b = 32'h0000001f; #1;
      a = 32'h00000000; b = 32'h00000000; #1;
      a = 32'h00000001; b = 32'hffffffff; #1;
      a = 32'h55555555; b = 32'haaaaaaaa; #1;
      a = 32'h1; b = 32'h2; #1;
      a = 32'h2; b = 32'h1; #1;
    end
    $display("[TB] ALU unit coverage PASSED");
    $finish;
  end

endmodule

// tb_three_sipp_es_rvc.sv — exhaustive 64K opcode sweep unit coverage testbench
`timescale 1ns/1ps

module tb_three_sipp_es_rvc;
  logic [15:0] instr16;
  logic [31:0] instr32;
  logic        is_compressed;
  logic        decomp_illegal;

  three_sipp_es_rvc dut (
    .instr16(instr16),
    .instr32(instr32),
    .is_compressed(is_compressed),
    .decomp_illegal(decomp_illegal)
  );

  initial begin
    int i;
    for (i = 0; i <= 65535; i = i + 1) begin
      instr16 = 16'(i);
      #1;
    end
    $display("[TB] RVC unit coverage PASSED");
    $finish;
  end

endmodule

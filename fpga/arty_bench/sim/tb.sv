`timescale 1ns/1ps
module tb;
  logic clk = 0, rst = 1; always #20 clk = ~clk;
  wire tx, done; wire [31:0] result;
  arty_soc #(.BAUD(12_500_000)) dut (.clk, .rst, .serial_tx(tx), .result, .done);
  initial begin repeat (8) @(negedge clk); rst = 0; end
  always @(posedge clk) if (done) begin $display("\n[TB] done result=%0d", result); $finish; end
endmodule

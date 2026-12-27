// Properties of the divide handshake, inserted into three_sipp_es_core by div_restart.sh.
//
// A divide result that arrives while X is frozen is kept in md_keep (md_have = 1).
//  FV_NOKEEP : in this configuration that never happens (md_have is always 0), so the
//              divider cannot be started a second time by the same instruction.
//  otherwise : the divider is never started while a result is waiting or arriving.
  logic [1:0] fv_age = 2'd0;            // cycles since the running divide started (3 = 3 or more)
  logic       fv_rst = 1'b1;
  always_ff @(posedge clk) begin
    fv_rst <= 1'b0;
    if (rst) fv_age <= 2'd0;
    else if (md_start) fv_age <= 2'd1;
    else if (md_done)  fv_age <= 2'd0;
    else if (fv_age != 2'd0 && fv_age != 2'd3) fv_age <= fv_age + 2'd1;
  end
  always_comb begin
    if (fv_rst) assume (rst);
    if (!fv_rst && !rst) begin
      // supporting facts, proved together with the property
      assert (md_inflight == (md_busy || md_done));
      assert ((fv_age != 2'd0) == md_inflight);
      assert (mbeat <= 2'd2);
      if (dbg_mode) assert (!fx_valid && !xw_valid && !rdr_q);     // Debug Mode: pipeline empty
      if (md_inflight) assert (fx_valid && x_is_div && !rdr_q);
      if (md_done) assert (fv_age >= 2'd2);
`ifdef FV_NOKEEP
      if (fv_age == 2'd3) assert (!xw_valid && !csr_we_eff && !ret_q);
      assert (!md_have);
`endif
      assert (!(md_start && (md_have || md_done)));
    end
  end

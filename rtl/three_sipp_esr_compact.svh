// Parameters of the compact configuration of three_sipp_es_core: RV32IMAC with Machine and
// User mode, no PMP, bit manipulation, debug, triggers or event counters.
`ifndef THREE_SIPP_ES_COMPACT_SVH
`define THREE_SIPP_ES_COMPACT_SVH
`define THREE_SIPP_ES_COMPACT_PARAMS \
  .SECURE(1'b1), .ZB(1'b0), .DEBUG(1'b0), .TRIGGERS(1'b0), .HPM(1'b0), .NPMP(0), \
  .FAST_DIV(1'b1), .SMALL(1'b1), .BTB_TGTW(19), .BTB_TAGW(11)
`endif

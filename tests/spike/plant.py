# plant.py <rtl dir> <out dir>: plants one bug at a time in a copy of the RTL; prints name and configuration (d, s, c)
import sys,os,shutil
R,O=sys.argv[1:3]
C='three_sipp_esr_core.sv'; D='common/three_sipp_esr_decode.sv'; S='common/three_sipp_esr_csr.sv'; P='common/three_sipp_esr_pmp.sv'
B=[('epc_irq','s',C,"tq_epc   <= fx_pc;","tq_epc   <= irq_now ? x_next_pc : fx_pc;"),
('mprv','s',S,"(U_MODE && mstatus[17]) ? (mstatus[12:11]==2'b11) : (priv==2'b11)","(priv==2'b11)"),
('tor_end','s',P,"(aw >= pa_prev) && (aw < pa)","(aw >= pa_prev) && (aw <= pa)"),
('irq_prio','d',S,"(mip[3]  & mie[3])  ? 4'd3  : 4'd7","(mip[7]  & mie[7])  ? 4'd7  : 4'd3"),
('instret_trap','d',C,"ret_q  <= !rst && x_go;","ret_q  <= !rst && ex_v && !ex_freeze;"),
('tw','s',C,"wfi_priv_fault  = priv_low && mstatus_tw &&","wfi_priv_fault  = 1'b0 && mstatus_tw &&"),
('amo_max','c',C,"wire amo_sgn = !xw_amo_f5[3];","wire amo_sgn = 1'b1;"),
('mul_sign','d',C,"wire signed [16:0] mul_bh = {mul_sb & op2[31], op2[31:16]};","wire signed [16:0] mul_bh = {1'b0, op2[31:16]};"),
('div_keep','s',C," && !(MD_CAN_WAIT && md_have)",""),
('mret_mpie','c',S,"mstatus[MIE_BIT]  <= mstatus[MPIE_BIT];","mstatus[MIE_BIT]  <= 1'b1;"),
('stale_pmp','s',C,"!use_stall && !mem_beat_stall && !csr_wait;","!use_stall && !mem_beat_stall;"),
('irq_late','d',C,"((csr_we_eff || irq_csr_q) && !dbg_mode)","(csr_we_eff && !dbg_mode)"),
('mtval_c','c',C,"((fx_len == 3'd2) ? 32'b0 : fx_instr)","fx_instr"),
('irq_squash','d',C,"!x_stall && !to_debug_now && !irq_now;","!x_stall && !to_debug_now;"),
('fencei','d',C,"redirect = ex_trap || take_irq || is_uret || d_is_mret || is_fencei ||","redirect = ex_trap || take_irq || is_uret || d_is_mret ||"),
('sys_fields','s',C,"({i[19:14], i[11:7]} == 11'd0)","!i[14]"),
('sys_f3','d',C,"(i[13:12] != 2'b00) ? csr_exists","(i[14:12] != 3'b000) ? csr_exists"),
('fence_f3','c',D,"OP_FENCE: if (funct3[2:1] != 2'b00) illegal=1;","OP_FENCE: ;")]
for n,c,f,a,b in B:
    s=open(f'{R}/{f}').read()
    if s.count(a)!=1: print('NOT_PLANTED',n,s.count(a),file=sys.stderr); continue
    shutil.copytree(R,f'{O}/{n}',dirs_exist_ok=True); open(f'{O}/{n}/{f}','w').write(s.replace(a,b)); print(n,c)

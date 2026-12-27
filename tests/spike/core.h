// 3-SIPP-ESR: what the core has and which differences the specification allows.
#ifndef SECURE
#define SECURE 0
#endif
#ifndef CPT
#define CPT 0
#endif
#define CORE_PRIV (SECURE ? "mu" : "m")
#define CORE_PMP (SECURE && !CPT ? 8 : 0)
#define CORE_IRQ 1
#define CORE_CSR 1
static const char *core_isa() { return CPT ? "rv32imac_zicsr_zifencei_zicntr_zicclsm_zcb" : SECURE ? "rv32imac_zicsr_zifencei_zicntr_zicclsm_zcb_zba_zbb_zbc_zbs_zicond_smepmp" : "rv32imac_zicsr_zifencei_zicntr_zicclsm_zcb_zba_zbb_zbc_zbs_zicond"; }
static bool sc_may_fail = false;
static void core_features(Feat &F) {
  F.zb = F.zicond = !CPT; F.u = SECURE; F.pmp = CORE_PMP; 
  F.rcsr = {0x300, 0x301, 0x304, 0x305, 0x310, 0x340, 0x341, 0x342, 0x343, 0x344, 0xB00, 0xB02, 0xB80, 0xB82, 0xC00, 0xC02, 0xC80, 0xC82, 0xF11, 0xF12, 0xF13, 0xF14, 0xF15, 0x7B0, 0x7B1, 0x015, 0x5C0, 0x180, 0x100, 0x105, 0x141, 0x001, 0xC20, 0xFFF};
  F.wcsr = {0x340, 0x341, 0x342, 0x343, 0x340, 0x341, 0xB02, 0xB82, 0xB00, 0x344, 0x310, 0xF14, 0xC02, 0x7B0};
  if (F.pmp) for (u32 a : {0x3A0, 0x3A1, 0x3A2, 0x3A3, 0x3B0, 0x3B3, 0x3B7, 0x3B8, 0x3BF, 0x747, 0x757}) F.rcsr.push_back(a);
  if (F.pmp) for (u32 a : {0x3A2, 0x3A3, 0x3B8, 0x3BF, 0x757}) F.wcsr.push_back(a);
}
// state that differs after a CSR write: the reason if the specification allows it, else null
static const char *accept(int csr, u32 d, u32 s, u32 written, Ref &r) {
  if (csr == 0x305 && written == 0x305 && (s & 3) == 1 && d == (s & ~3u)) return "mtvec.MODE is WARL: this core has direct mode only";
  u32 q = r.word(r.csr(0x341));                 // the instruction that trapped
  if (csr == 0x342 && (q & 0x7f) == 0x2f && ((d == 6 && s == 7) || (d == 4 && s == 5)) && (r.csr(0x343) & 3)) return "misaligned LR/SC/AMO: misaligned exception instead of access fault (A extension allows both)";
  if (csr == 0x343 && s && r.csr(0x342) == 2 && d == 0) return "mtval = 0 for an illegal instruction (allowed)";
  return nullptr; }
// a CSR read whose value depends on the implementation
static const char *accept_read(u32 csr, u32 d, u32 s, u32 mip) { (void)s;
  if (csr == 0xB00 || csr == 0xC00 || csr == 0xB80 || csr == 0xC80) return "mcycle counts clock cycles";
  if (csr == 0x344 && d == ((mip & 1) << 7 | (mip >> 1 & 1) << 3 | (mip >> 2 & 1) << 11)) return "mip shows the interrupt lines";
  if (csr == 0xF12 && d == 0x41535452) return "marchid is chosen by the implementation";
  return nullptr; }

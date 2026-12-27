#!/usr/bin/env python3
"""mkconfig_compact.py <config dir made by 5-SIPP-ESR/verif/act/mkconfig.py for "esr3", SECURE=1>

Changes that description into the compact configuration (rtl/three_sipp_esr_compact.svh), in
place: no bit manipulation, no PMP, no event counters. Zcb is not declared because its
sign/zero-extension instructions need Zbb; c.lbu, c.mul etc. exist but are not certified.
"""
import json, sys, yaml
d = sys.argv[1]; old = "sipp-esr3-secure"; new = "sipp-esr3-compact"
c = yaml.safe_load(open(f"{d}/{old}.yaml")); p = c["params"]
c["name"] = new; c["description"] = "3-SIPP-ESR compact (RV32IMAC, M+U)"
gone = {"B", "Zba", "Zbb", "Zbc", "Zbs", "Zbkc", "Zicond", "Zcb"}
c["implemented_extensions"] = [e for e in c["implemented_extensions"] if e["name"] not in gone]
p.pop("MUTABLE_MISA_B", None)
p["NUM_PMP_ENTRIES"] = 0
for k in ("NUM_USABLE_PMP_ENTRIES", "PMP_GRANULARITY", "PMP_NA4_SUPPORTED", "PMP_NAPOT_SUPPORTED", "PMP_TOR_SUPPORTED"): p.pop(k, None)
p["HPM_COUNTER_EN"] = [False] * 32; p.pop("HPM_EVENTS", None)
for i in range(3, 7): p.pop(f"HPM_COUNTER{i}_WIDTH", None)
yaml.safe_dump(c, open(f"{d}/{new}.yaml", "w"), sort_keys=False)
j = json.load(open(f"{d}/sail.json"))
for k in gone: j["extensions"][k]["supported"] = False
j["memory"]["pmp"].update({"count": 0, "usable_count": 0})
j["base"]["writable_hpm_counters"]["value"] = "0x0000_0000"
json.dump(j, open(f"{d}/sail.json", "w"), indent=1)
t = open(f"{d}/test_config.yaml").read().replace(old, new); open(f"{d}/test_config.yaml", "w").write(t)

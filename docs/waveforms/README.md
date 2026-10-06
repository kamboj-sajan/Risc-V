# Waveforms

Generated from real simulation VCDs:

```
python3 scripts/run_all.py --filter "hazards/(fwd_ex_ex|load_use_rs1|branches)$" --waves
python3 scripts/pipeview.py build/run/pipe-icarus/hazards/<test>/waves.vcd \
    --dis build/tests/hazards/<test>.dis --event {fwd|stall|flush} --svg <out>.svg
```

| file | event |
|------|-------|
| `fwd_ex_ex_fwd.{svg,txt}` | first instruction with one operand forwarded from EX/MEM and the other from MEM/WB |
| `load_use_rs1_stall.{svg,txt}` | first load-use stall |
| `branches_flush.{svg,txt}` | first taken-branch redirect and flush |

Cycle numbers are the value of the core's `cycles` performance counter
during that clock period. Signals are sampled on the falling edge. VCDs are
not committed because they can be regenerated with the commands above
(`*.vcd` is in `.gitignore`).

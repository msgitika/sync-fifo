Synthesis Reports

Raw tool output behind the tables in `docs/synthesis_report.md`.

| File               | Flow                          | Configuration      |
| `synth_d16_w8.log` | Yosys generic synthesis       | depth 16, width 8  |
| `synth_d32_w8.log` | Yosys generic synthesis       | depth 32, width 8  |
| `synth_d16_w16.log`| Yosys generic synthesis       | depth 16, width 16 |
| `ice_d16_w8.log`   | Yosys iCE40 synthesis         | depth 16, width 8  |
| `ice_d32_w8.log`   | Yosys iCE40 synthesis         | depth 32, width 8  |
| `ice_d16_w16.log`  | Yosys iCE40 synthesis         | depth 16, width 16 |
| `pnr_d16_w8.log`   | nextpnr-ice40 place and route | depth 16, width 8  |
| `pnr_d32_w8.log`   | nextpnr-ice40 place and route | depth 32, width 8  |
| `pnr_d16_w16.log`  | nextpnr-ice40 place and route | depth 16, width 16 |

Tools: Yosys 0.71+164, nextpnr-ice40 0.11.1 (YosysHQ OSS CAD Suite).
Target: Lattice iCE40 HX8K, package ct256, 50 MHz target.
Commands used are listed in `docs/synthesis_report.md`.

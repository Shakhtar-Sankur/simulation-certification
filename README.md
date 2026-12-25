# Physics-rule certification of government simulation software

Cities, water boards and regulators make decisions with **USGS MODFLOW** (groundwater) and **EPA SWMM** (urban drainage).
This project tests them with **physics rules that have exact answers**, applied to hundreds of random models:

- mirror the model and the answer must mirror;
- convert feet to metres and the answer must not change;
- list the same inputs in another order and the answer must not change;
- double every stress and the answer must double (linear models);
- and so on.

Full report: [`report/Certification-MODFLOW-SWMM.pdf`](report/Certification-MODFLOW-SWMM.pdf) (first version). Correction: its SWMM runs wrote inputs with 12 significant digits, which hid the 1e-12 change in 18 of 24 kinematic-wave networks, so its "up to 0.29%" understates that test. The table below uses 17 digits.
Full report: [`report/Certification-MODFLOW-SWMM.pdf`](report/Certification-MODFLOW-SWMM.pdf).

## Verdict

| program | result |
|---|---|
| **MODFLOW 6.8.2** | **passes.** 299 valid models (149 linear, 150 nonlinear with water table, rivers and drains). Every rule holds to about 1e-11 of the head range |
| **EPA SWMM 5.2.4** | **3 findings, each with a tested fix, all reproduced by an independent reviewer** (below) |

### SWMM findings
Reported to EPA as [issue 253](https://github.com/USEPA/Stormwater-Management-Model/issues/253) (buffer overflow), [issue 254](https://github.com/USEPA/Stormwater-Management-Model/issues/254) (unit constants) and [issue 255](https://github.com/USEPA/Stormwater-Management-Model/issues/255) (kinematic-wave tolerance).
All three were independently reproduced by Robert Dickinson on 25 Dec 2026. His review led to the revised patches below.

1. **Buffer overflow on the input path.** `getAbsolutePath()` writes `realpath()` output (needs 4096 bytes) into the 260-byte `InpDir`.
   Any relative input path aborts a fortified Linux build, and long paths overflow (AddressSanitizer: global-buffer-overflow, 326-byte write).
   Fix: `swmm/patches/inpdir_overflow.patch` (revised). The folder is resolved into a heap buffer and copied only if it fits; otherwise the run stops with ERROR 303.
   The first version left the folder empty when it did not fit, so a relative rain file was silently read from the run folder (found in review).
   Test: `swmm/repro/inpdir_test.sh /path/to/runswmm /tmp/work`. A correct build reads 1.000 in of rain or stops with an error, never 0.050.
2. **Rounded unit constants.** For example, m³ → ft³ uses 0.02832 instead of 0.028316846592. As a result, the same network gives different flows in
   US and metric units (outfall peak 1.05% in `swmm/repro/units_*.inp`). Fix: `swmm/patches/unit_constants.patch` (flow, volume, area, wind speed, mass)
   and `swmm/patches/report_constants.patch` (the duplicate factors in `consts.h` and the summary volumes in `statsrpt.c`).
   Dynamic wave: the US/SI difference drops from 1.2% to 8.5e-8. Kinematic wave: most of the difference comes from finding 3, so both fixes are needed there.
3. **Loose kinematic-wave tolerance** (`EPSIL = 0.001`). Flows jump on 1e-12 input changes, and listing the subcatchments in another
   order changes the outfall peak by 0.25% (`swmm/repro/order_*.inp`). `swmm/patches/kinwave_tolerance.patch` sets `EPSIL = 1e-6`.
   A tighter tolerance also exposed a water-balance error: when inflow exceeds full flow, the inflow was capped only after the solve.
   `swmm/patches/kinwave_inflow_cap.patch` caps it before the solve.

**Results on 60 random networks** (24 kinematic wave, 36 dynamic wave; inputs written with 17 significant digits; files `results/swmm/batch60_17digit_*.jsonl`):

| kinematic-wave networks | 1e-12 change | subcatchment order | US vs SI | Newton evaluations per solve | routing continuity error, mean / worst |
|---|---|---|---|---|---|
| SWMM 5.2.4 as released | 92% (a junction depth flips) | 0.53% | 92% | 1.6 | 1.3% / -8.3% |
| tolerance 1e-6 | 1.3e-5 | 8.4e-6 | 1.5e-4 | 5.2 | 2.0% / -9.8% |
| tolerance 1e-10 | 2.3e-8 | 1.3e-8 | 1.6e-4 | 10.6 | 2.0% / -9.8% |
| tolerance 1e-6 + exact units | 1.4e-5 | 8.4e-6 | 1.7e-5 | 5.2 | 2.0% / -9.8% |
| tolerance 1e-6 + exact units + inflow cap | 1.6e-5 | 8.5e-6 | 2.1e-5 | 5.3 | 0.7% / -4.6% |

Values are the largest change in any link flow or node depth, relative to the largest value in the run.
On `order_a.inp` the full set of fixes gives identical peaks for both orders and brings the routing continuity error from -1.64% to -0.11%;
the outfall peak falls from 10.55 to 10.05 cfs because the excess inflow is no longer counted twice. The remaining error is not fixed here:
when the solver finds no root with positive area, the outflow area is set to zero (noted in review).

Run the reproducers: `pip install swmm-toolkit numpy` then `python swmm/repro/repro.py`.

## Layout
| path | what |
|---|---|
| `modflow/mf6hunt.py` | linear (confined) round: mirror, transpose, scaling, superposition, well order, well split, solver, budget |
| `modflow/mf6nl.py` | nonlinear round (Newton, water table, rivers, drains): mirror, transpose, river order, drain split, package split, preconditioner, budget |
| `swmm/swmmhunt.py` | SWMM round: rename, reorder, units, continuity |
| `swmm/repro/` | two-file reproducers and `repro.py` |
| `swmm/patches/` | the fixes, against SWMM v5.2.4 (five patches, each applies on its own) |
| `swmm/issue-drafts/` | write-ups for EPA's issue tracker |
| `results/` | every run as JSON lines. `batch60_17digit_*` = current runs (`kw` = Newton evaluations, solves). `batch60_stock/p2/p4/p3` = first runs with 12-digit inputs |

MODFLOW: get the official `mf6` executable (USGS release or `conda install -c conda-forge modflow6`) and set `MF6=/path/to/mf6`.
Model inputs are written at full double precision. With flopy's default of 7 significant digits, scaling and superposition only hold to about 1e-7.

## Licence
MIT

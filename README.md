# Physics-rule certification of government simulation software

Cities, water boards and regulators make decisions with **USGS MODFLOW** (groundwater) and **EPA SWMM** (urban drainage).
This project tests them with **physics rules that have exact answers**, applied to hundreds of random models:

- mirror the model and the answer must mirror;
- convert feet to metres and the answer must not change;
- list the same inputs in another order and the answer must not change;
- double every stress and the answer must double (linear models);
- and so on.

Any disagreement beyond rounding is a defect, and it comes with a repeatable test case.
Full report: [`report/Certification-MODFLOW-SWMM.pdf`](report/Certification-MODFLOW-SWMM.pdf).

## Verdict

| program | result |
|---|---|
| **MODFLOW 6.8.2** | **passes.** 299 valid models (149 linear, 150 nonlinear with water table, rivers and drains). Every rule holds to about 1e-11 of the head range |
| **EPA SWMM 5.2.4** | **3 findings, each with a tested fix** (below) |

### SWMM findings
Reported to EPA as [issue 253](https://github.com/USEPA/Stormwater-Management-Model/issues/253) (buffer overflow), [issue 254](https://github.com/USEPA/Stormwater-Management-Model/issues/254) (unit constants) and [issue 255](https://github.com/USEPA/Stormwater-Management-Model/issues/255) (kinematic-wave tolerance).

1. **Buffer overflow on the input path.** `getAbsolutePath()` writes `realpath()` output (needs 4096 bytes) into the 260-byte `InpDir`.
   Any relative input path aborts a fortified Linux build, and long paths overflow (AddressSanitizer: global-buffer-overflow, 326-byte write).
   Fix: `swmm/patches/inpdir_overflow.patch`.
2. **Rounded unit constants.** For example, m³ → ft³ uses 0.02832 instead of 0.028316846592. As a result, the same network gives up to **3.3%** different flows in
   US and metric units (outfall peak 1.05% in `swmm/repro/units_*.inp`). Fix: `swmm/patches/unit_constants.patch`. With it, the difference is 8e-8.
3. **Loose kinematic-wave tolerance** (`EPSIL = 0.001`). Flows jump on 1e-12 input changes, and listing the subcatchments in another
   order changes flows by up to **0.67%** (outfall peak 0.25% in `swmm/repro/order_*.inp`). With `EPSIL = 1e-10`, the difference is at most 1.3e-8.
   Patch: `swmm/patches/kinwave_tolerance.patch`. The open point is in the report.

Run the reproducers: `pip install swmm-toolkit numpy` then `python swmm/repro/repro.py`.

## Layout
| path | what |
|---|---|
| `modflow/mf6hunt.py` | linear (confined) round: mirror, transpose, scaling, superposition, well order, well split, solver, budget |
| `modflow/mf6nl.py` | nonlinear round (Newton, water table, rivers, drains): mirror, transpose, river order, drain split, package split, preconditioner, budget |
| `swmm/swmmhunt.py` | SWMM round: rename, reorder, units, continuity |
| `swmm/repro/` | two-file reproducers and `repro.py` |
| `swmm/patches/` | the three fixes, against SWMM v5.2.4 |
| `swmm/issue-drafts/` | write-ups for EPA's issue tracker |
| `results/` | every run as JSON lines. `batch60_stock/p2/p4/p3` = SWMM as released / tight tolerance / exact constants / both |

MODFLOW: get the official `mf6` executable (USGS release or `conda install -c conda-forge modflow6`) and set `MF6=/path/to/mf6`.
Model inputs are written at full double precision. With flopy's default of 7 significant digits, scaling and superposition only hold to about 1e-7.

## Licence
MIT

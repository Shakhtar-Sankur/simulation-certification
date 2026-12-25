**Title:** Rounded unit-conversion constants make the same model give different results in US and SI units (up to 1% in outfall peak flow)

**Version:** 5.2.4; unchanged on `master` and `develop`.

**What happens**

A model converted exactly from US to SI units (1 ft = 0.3048 m, 1 in = 25.4 mm, 1 ac = 0.40468564224 ha) should give the same physical answer. It doesn't, because several factors in `swmm5.c` are rounded to 4–5 significant digits:

| constant | in swmm5.c | exact | relative error |
|---|---|---|---|
| LANDAREA, US (ac → ft²) | 2.2956e-5 | 1/43560 = 2.2956841…e-5 | 3.7e-5 |
| LANDAREA, SI (ha → ft²) | 0.92903e-5 | 1/107639.104… = 0.9290304e-5 | 4.3e-7 |
| VOLUME, SI (m³ → ft³) | 0.02832 | 0.028316846592 | 1.1e-4 |
| Qcf CMS | 0.02832 | 0.028316846592 | 1.1e-4 |
| Qcf LPS | 28.317 | 28.316846592 | 5.4e-6 |
| Qcf GPM | 448.831 | 448.8311688… | 3.8e-7 |
| Qcf MGD | 0.64632 | 0.6463168888… | 4.8e-6 |
| Qcf MLD | 2.4466 | 2.4465755455… | 1.0e-5 |

The routing amplifies these differences of about 1e-4.

**Measured** on 60 random networks (tree drainage, circular conduits, Horton infiltration, 6 h storm), comparing every link flow and node depth at every report step:

| | largest difference, US vs SI |
|---|---|
| KINWAVE, 5.2.4 as released | 3.3% of peak flow (median 0.57%) |
| DYNWAVE, 5.2.4 as released | 1.2% (median 0.037%) |
| both, exact constants (+ tight KW tolerance, issue 3) | 8.5e-8 (float32 output precision) |

[`units_us.inp`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/units_us.inp) / [`units_si.inp`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/units_si.inp) (same network, exact conversion) and [`repro.py`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/repro.py): peak outfall flow 7.6130 cfs (US) vs 7.5334 cfs (SI converted back), **1.05% apart**; 3.35% somewhere in the network.

**Fix (tested)** — [`unit_constants.patch`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/patches/unit_constants.patch): replace the factors with exact values. With exact constants, the DYNWAVE US-vs-SI difference falls from up to 1.2% to 8.5e-8. For CFS models only the LANDAREA factor changes (3.7e-5 relative).

All test files, patches and the full test report: https://github.com/Shakhtar-Sankur/simulation-certification

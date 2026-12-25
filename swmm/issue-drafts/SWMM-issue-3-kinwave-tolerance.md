**Title:** Kinematic-wave results depend on the order of [SUBCATCHMENTS] and jump on 1e-12 input changes (EPSIL = 0.001 in kinwave.c)

**Version:** 5.2.4; unchanged on `master` and `develop`.

**What happens**

The same KINWAVE model with the subcatchments listed in a different order gives different flows. In [`order_a.inp`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/order_a.inp) / [`order_b.inp`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/order_b.inp) (identical except that `[SUBCATCHMENTS]`, `[SUBAREAS]` and `[INFILTRATION]` are listed in reverse order), peak outfall flow is 10.4472 vs 10.4736 cfs (**0.25% apart**).

Changing one subcatchment's area by a relative 1e-12 changes flows by 0.15–0.29%. Re-ordering only changes floating-point rounding (the 16th digit), so this sensitivity explains the order dependence. In one network, a 1e-12 change flipped whether a junction reported flooding at a report step (depth 10.08 ft vs 0.82 ft).

**Cause**

`kinwave.c` solves the continuity equation for each conduit with `findroot_Newton(..., tol = EPSIL, ...)`, where `EPSIL = 0.001` is an absolute tolerance on the normalised area A/Afull. The root finder stops when its last step is below 0.001. A tiny input change can decide whether one more iteration happens, which moves the stored area by up to about 1e-3 of full area and so changes the outflow by up to a few percent. The error is then carried forward, because the next step starts from this one.

I traced one case step by step: inflow to conduit C1 was identical in both runs to 9 digits, but C1's outflow differed by 1.1% (0.33224 vs 0.32858 cfs) at the first step where they split. No pipe was full and no node was flooding.

**Measured** on 60 random networks (24 KINWAVE):

| | 1e-12 area change | subcatchments reordered |
|---|---|---|
| EPSIL = 0.001 (as released) | up to 0.29% (6 of 24 networks above 1e-6) | up to 0.67% (12 of 24) |
| EPSIL = 1e-10 | at most 1.3e-8 | at most 1.3e-8 |

DYNWAVE is not affected (1e-12 changes give at most 5e-16).

**Possible fix** — [`kinwave_tolerance.patch`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/patches/kinwave_tolerance.patch) sets `EPSIL` to 1e-10 (Newton converges quadratically, so the extra cost is one or two iterations). One thing I noticed and can't explain yet: with the tighter tolerance, the reported flow-routing continuity error went up on some networks (largest across the 24 KINWAVE networks: 8.3% → 9.8%). So this may deserve a closer look rather than just a constant change.

All test files, patches and the full test report: https://github.com/Shakhtar-Sankur/simulation-certification

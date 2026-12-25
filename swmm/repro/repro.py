"""Two SWMM 5.2.4 reproducers.  pip install swmm-toolkit==0.17.0 numpy ; python repro.py

1. order_a.inp / order_b.inp: the same kinematic-wave model; B lists the subcatchments in reverse order.
2. units_us.inp / units_si.inp: the same kinematic-wave model; SI copy has every input converted exactly
   (1 ft = 0.3048 m, 1 in = 25.4 mm, 1 ac = 0.40468564224 ha).
In both pairs the physical system is identical, so the results should agree to rounding."""
import os, sys, tempfile, numpy as np
from swmm.toolkit import solver, output, shared_enum as E
CFS = 0.028316846592            # m3/s per ft3/s (exact)
HERE = os.path.dirname(os.path.abspath(__file__))

def run(name):
    d = tempfile.mkdtemp(); p = os.path.join(HERE, name)
    solver.swmm_run(p, os.path.join(d, 'r.rpt'), os.path.join(d, 'r.out'))
    h = output.init(); output.open(h, os.path.join(d, 'r.out'))
    n = output.get_times(h, E.Time.NUM_PERIODS); nl = output.get_proj_size(h)[E.ElementType.LINK]
    f = {output.get_elem_name(h, E.ElementType.LINK, i): np.array(output.get_link_series(h, i, E.LinkAttribute.FLOW_RATE, 0, n - 1)) for i in range(nl)}
    output.close(h); return f

def compare(a, b, factor, label):
    A, B = run(a), run(b)
    sec = open(os.path.join(HERE, a)).read().split('[CONDUITS]')[1].split('[')[0].split('\n')
    out = next(l.split()[0] for l in sec if len(l.split()) > 2 and l.split()[2] == 'OUT')   # conduit discharging to the outfall
    pa, pb = A[out].max(), B[out].max() * factor
    worst = max(np.abs(A[k] - B[k] * factor).max() for k in A) / max(np.abs(v).max() for v in A.values())
    print(f'{label}\n  peak outfall flow: {pa:.4f} vs {pb:.4f} cfs  ({100 * abs(pb - pa) / pa:.3f}% apart)'
          f'\n  largest flow difference anywhere in the network: {100 * worst:.3f}% of the peak flow\n')

print('SWMM engine', solver.swmm_get_version(), '\n')
compare('order_a.inp', 'order_b.inp', 1.0, '1. Same model, subcatchments listed in reverse order')
compare('units_us.inp', 'units_si.inp', 1 / CFS, '2. Same model in US units and in SI units')

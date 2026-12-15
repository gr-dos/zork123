"""Compare the instructions an original story and its port executed.

usage: python3 -I analyse.py ORIG.z3 ORIG.prof PORT.z3 PORT.prof PORT.dbg

ORIG.prof and PORT.prof come from z16 with z16-count.patch (Z16_PROF);
PORT.dbg is Inform's gameinfo.dbg for the port (inform6 -k), which
names its routines. Prints the totals, the opcodes with the most extra
executions, the port's busiest routines and the extra instructions by
cause (m2/PERFORMANCE.md).
"""
import bisect
import collections
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from zdis import decode  # noqa: E402

# the translator's run-time routines (scripts/zil2inf), each standing in
# for one instruction of the original
HELPERS = {'ZWORD_INDEX', 'ZINIT_WORDS', 'ZINIT_TREE', 'ZWORD_BYTE', 'ZGETP',
           'ZPUTP', 'ZGETPT', 'ZPTSIZE', 'ZNEXTP', 'ZVALUE'}


def load(prof):
    pcs = {}
    for line in open(prof):
        kind, a, n = line.split()
        if kind == 'pc':
            pcs[int(a)] = int(n)
    return pcs


def stats(story, pcs):
    s = open(story, 'rb').read()
    ops = collections.Counter()
    r = collections.Counter()
    for a, n in pcs.items():
        name, operands, _, _, length = decode(s, a)
        ops[name] += n
        r['total'] += n
        if name in ('inc', 'dec'):
            n2 = decode(s, a + length)
            n3 = decode(s, a + length + n2[4])
            # inc/dec X, push X, compare sp: where inc_chk/dec_chk is one
            if n2[0] == 'push' and n3[0] in ('jl', 'jg', 'je') and n3[1][0] == ('v', 0):
                r['incdec'] += 2 * n
    return ops, r


def routines(dbg):
    d = open(dbg).read()
    return sorted((int(a), int(b), name) for name, a, b in re.findall(
        r'<routine><identifier>([^<]*)</identifier><value>[^<]*</value>'
        r'<address>\s*(\d+)</address><byte-count>(\d+)</byte-count>', d))


def main(orig, orig_prof, port, port_prof, dbg):
    oops, o = stats(orig, load(orig_prof))
    pcs = load(port_prof)
    pops, p = stats(port, pcs)
    extra = p['total'] - o['total']
    print(f"instructions: original {o['total']}, port {p['total']} "
          f"(x{p['total'] / o['total']:.2f}), extra {extra}")
    print()
    print(f"{'opcode':14}{'original':>10}{'port':>10}{'extra':>10}")
    for k in sorted(set(oops) | set(pops), key=lambda k: oops[k] - pops[k])[:12]:
        print(f"{k:14}{oops[k]:10}{pops[k]:10}{pops[k] - oops[k]:10}")

    rs = routines(dbg)
    starts = [r[0] for r in rs]
    by = collections.Counter()
    for a, n in pcs.items():
        i = bisect.bisect_right(starts, a) - 1
        by[rs[i][2] if i >= 0 and a < rs[i][0] + rs[i][1] else '?'] += n
    print()
    print('the port\'s busiest routines')
    for k, v in by.most_common(10):
        print(f"{v:10} {100 * v / p['total']:5.1f}%  {k}")

    helpers = {k: v for k, v in by.items() if k in HELPERS}
    rows = [
        ('inc/dec, push, compare (one IGRTR?/DLESS? in ZILCH)', p['incdec']),
        ('more jumps (loop exits not folded into a branch)', pops['jump'] - oops['jump']),
        ('run-time helpers: ' + ', '.join(
            f'{k} {v}' for k, v in sorted(helpers.items(), key=lambda kv: -kv[1])[:4]),
         sum(helpers.values())),
    ]
    rows.append(('the rest', extra - sum(v for _, v in rows)))
    print()
    print('the extra instructions by cause')
    for k, v in rows:
        print(f"{v:10} {100 * v / extra:5.1f}%  {k}")


if __name__ == '__main__':
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    main(*sys.argv[1:])

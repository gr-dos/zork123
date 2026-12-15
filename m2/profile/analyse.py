"""Compare the instructions an original story and its port executed.

usage: python3 -I analyse.py ORIG.z3 ORIG.prof PORT.z3 PORT.prof PORT.dbg

ORIG.prof and PORT.prof come from z16 with z16-count.patch (Z16_PROF);
PORT.dbg is Inform's gameinfo.dbg for the port (inform6 -k), which
names its routines. Prints the totals, the opcodes with the most extra
executions, the port's busiest routines, and estimates of where the
extra instructions come from (m2/PERFORMANCE.md).

The estimates are disjoint: each executed instruction of the port is
counted in one of them at most.
  helpers       every instruction inside the translator's run-time
                routines (HELPERS), each of which stands in for one
                instruction of the original
  counter       outside the helpers, inc X; push X; jg sp Y (or dec X;
                push X; jl sp Y): the push and the compare, which ZILCH's
                one inc_chk (dec_chk) does not need. Counted only where
                all three ran equally often; anything else is reported
                as unmatched, not counted.
  loop exit     outside the helpers, a jump back that follows a return
                that a branch skips: C ?(to J); RETURN; J: jump back.
                ZILCH folds the test into one branch back.
The rest is the extra total less these estimates: a net figure, since
the original's own instructions are not attributed.

Bad input stops it with a message: a profile with the wrong format, no
end, or counts that do not add up; an address that is not an
instruction (zdis.DecodeError).
"""
import bisect
import collections
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from zdis import DecodeError, decode  # noqa: E402

# the translator's run-time routines (scripts/zil2inf), each standing in
# for one instruction of the original
HELPERS = {'ZWORD_INDEX', 'ZINIT_WORDS', 'ZINIT_TREE', 'ZWORD_BYTE', 'ZGETP',
           'ZPUTP', 'ZGETPT', 'ZPTSIZE', 'ZNEXTP', 'ZVALUE'}
RETURNS = {'rtrue', 'rfalse', 'ret', 'ret_popped', 'print_ret'}


class ProfileError(ValueError):
    pass


def load_profile(path):
    """{address: count} and {opcode: count}, checked against the total."""
    pcs, ops, total, first = {}, {}, None, None
    with open(path) as fp:
        lines = fp.readlines()
    for n, line in enumerate(lines, 1):
        f = line.split()
        if first is None:
            first = f
            if f != ['z16-count', '1']:
                raise ProfileError('%s: not a z16-count 1 profile' % path)
            continue
        if total is not None:
            raise ProfileError('%s:%d: data after the end' % (path, n))
        if len(f) == 3 and f[0] in ('pc', 'op') and f[1].isdigit() and f[2].isdigit():
            (pcs if f[0] == 'pc' else ops)[int(f[1])] = int(f[2])
        elif len(f) == 2 and f[0] == 'end' and f[1].isdigit():
            total = int(f[1])
        else:
            raise ProfileError('%s:%d: not a profile line: %r' % (path, n, line))
    if first is None:
        raise ProfileError('%s: empty' % path)
    if total is None:
        raise ProfileError('%s: no end line: the profile is incomplete' % path)
    if sum(pcs.values()) != total or sum(ops.values()) != total:
        raise ProfileError('%s: the counts (%d by address, %d by opcode) are not the total %d'
                           % (path, sum(pcs.values()), sum(ops.values()), total))
    return pcs, ops


def routines(dbg):
    """[(address, length, name)] sorted, from Inform's gameinfo.dbg."""
    with open(dbg) as fp:
        d = fp.read()
    rs = sorted((int(a), int(b), name) for name, a, b in re.findall(
        r'<routine><identifier>([^<]*)</identifier><value>[^<]*</value>'
        r'<address>\s*(\d+)</address><byte-count>(\d+)</byte-count>', d))
    if not rs:
        raise ProfileError('%s: no routines' % dbg)
    return rs


def routine_of(rs, starts, a):
    i = bisect.bisect_right(starts, a) - 1
    return rs[i][2] if i >= 0 and a < rs[i][0] + rs[i][1] else None


def decoded(story, pcs):
    return {a: decode(story, a) for a in pcs}


def opcode_counts(ins, pcs):
    c = collections.Counter()
    for a, n in pcs.items():
        c[ins[a].name] += n
    return c


def attribute(story, pcs, rs=None):
    """The estimates above, for one story: a Counter of 'helpers',
    'counter', 'loop exit', and 'unmatched counter' (occurrences of the
    counter pattern whose three counts differ), plus per-routine counts
    under ('routine', NAME) when rs is given."""
    ins = decoded(story, pcs)
    starts = [r[0] for r in rs] if rs else []
    where = {a: routine_of(rs, starts, a) for a in pcs} if rs else {}
    c = collections.Counter()
    done = set()
    for a, n in pcs.items():
        if rs:
            c[('routine', where[a] or '?')] += n
            if where[a] in HELPERS:
                c['helpers'] += n
                done.add(a)
    helper = set(done)
    # loop exit: C ?(to J); RETURN; J: jump back. J is counted; C may
    # itself be a counter test's compare.
    for a in sorted(pcs):
        if a in helper:
            continue
        i = ins[a]
        if i.branch is None or i.name == 'jump' or not isinstance(i.branch[1], int):
            continue
        r = a + i.length
        try:
            ret = decode(story, r)
        except DecodeError:
            continue
        j = r + ret.length
        if ret.name in RETURNS and i.branch[1] == j and j in pcs and j not in done:
            jmp = ins[j]
            if jmp.name == 'jump' and jmp.branch[1] < j:
                c['loop exit'] += pcs[j]
                done.add(j)
    # counter: inc X; push X; jg sp Y   or   dec X; push X; jl sp Y
    for a in sorted(pcs):
        if a in helper:
            continue
        i, n = ins[a], pcs[a]
        if i.name not in ('inc', 'dec') or i.operands[0][0] != 'c':
            continue
        x = i.operands[0][1]
        b = a + i.length
        try:
            push = decode(story, b)
            cmpa = b + push.length
            cmp = decode(story, cmpa)
        except DecodeError:     # data after it: not the pattern
            continue
        want = 'jg' if i.name == 'inc' else 'jl'
        if (push.name == 'push' and push.operands == [('v', x)]
                and cmp.name == want and cmp.operands[0] == ('v', 0)
                and b not in done and cmpa not in done):
            if pcs.get(b, 0) == n and pcs.get(cmpa, 0) == n:
                c['counter'] += 2 * n
                done.update((b, cmpa))
            else:
                c['unmatched counter'] += 1
    return c


def main(orig, orig_prof, port, port_prof, dbg):
    try:
        with open(orig, 'rb') as fo, open(port, 'rb') as fpo:
            ostory, pstory = fo.read(), fpo.read()
        opcs, _ = load_profile(orig_prof)
        ppcs, _ = load_profile(port_prof)
        rs = routines(dbg)
        oops = opcode_counts(decoded(ostory, opcs), opcs)
        pops = opcode_counts(decoded(pstory, ppcs), ppcs)
        oc = attribute(ostory, opcs)
        pc = attribute(pstory, ppcs, rs)
    except (ProfileError, DecodeError, OSError) as e:
        sys.exit('analyse.py: %s' % e)
    print(report(sum(opcs.values()), sum(ppcs.values()), oops, pops, oc, pc), end='')


def report(ot, pt, oops, pops, oc, pc):
    """The report, as text, from the totals (original, port), the opcode
    counts and attribute()'s counts. Shares of the extra instructions
    are given only when the port runs more than the original; otherwise
    the estimates are bare counts, and the report says the port is level
    with or below the original."""
    out = []
    say = out.append
    extra = pt - ot
    ratio = f"x{pt / ot:.2f}" if ot else "no ratio: the original ran nothing"
    say(f"instructions: original {ot}, port {pt} ({ratio}), port less original {extra:+d}")
    if extra == 0:
        say("the port runs as many instructions as the original")
    elif extra < 0:
        say(f"the port runs {-extra} fewer instructions than the original")
    say('')
    say(f"{'opcode':14}{'original':>10}{'port':>10}{'extra':>10}")
    for k in sorted(set(oops) | set(pops), key=lambda k: (oops[k] - pops[k], k))[:12]:
        say(f"{k:14}{oops[k]:10}{pops[k]:10}{pops[k] - oops[k]:+10d}")
    say('')
    say("the port's busiest routines")
    by = sorted(((v, k[1]) for k, v in pc.items() if isinstance(k, tuple)), reverse=True)
    for v, k in by[:10]:
        say(f"{v:10} {100 * v / pt:5.1f}%  {k}" if pt else f"{v:10}  {k}")
    helpers = sorted(((v, k[1]) for k, v in pc.items()
                      if isinstance(k, tuple) and k[1] in HELPERS), reverse=True)
    rows = [
        ('counter tests: push and compare after inc/dec (one inc_chk/dec_chk in ZILCH)',
         pc['counter']),
        ('loop exits: a jump back after a skipped return (one branch in ZILCH)',
         pc['loop exit']),
        ('run-time helpers: ' + ', '.join(f'{k} {v}' for v, k in helpers[:4]),
         pc['helpers']),
    ]
    say('')
    if extra > 0:
        say('the extra instructions, estimated by cause (disjoint)')
        for k, v in rows:
            say(f"{v:10} {100 * v / extra:5.1f}%  {k}")
        rest = extra - sum(v for _, v in rows)
        say(f"{rest:10} {100 * rest / extra:5.1f}%  the rest (net: the extra total less the estimates)")
    else:
        say('no extra instructions to divide: the candidates, as counts (disjoint)')
        for k, v in rows:
            say(f"{v:10}  {k}")
    say('')
    other_jumps = pops['jump'] - pc['loop exit'] - oops['jump']
    say(f"other jumps, port less original (not attributed): {other_jumps:+d}")
    say(f"the same patterns in the original: counter {oc['counter']}, loop exit {oc['loop exit']}")
    if pc['unmatched counter'] or oc['unmatched counter']:
        say(f"counter patterns not counted, their three counts differing: "
            f"port {pc['unmatched counter']}, original {oc['unmatched counter']}")
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    main(*sys.argv[1:])

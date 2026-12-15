"""Fixtures for zdis.py and analyse.py: python3 -I m2/profile/test_profile.py"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import analyse  # noqa: E402
from zdis import DecodeError, decode  # noqa: E402


class Decode(unittest.TestCase):
    def d(self, bs, a=0):
        return decode(bytes(bs), a)

    def test_long_form_constants_and_short_branch(self):
        i = self.d([0x01, 0x05, 0x07, 0xC3])          # je 5 7 ?(+3)
        self.assertEqual(i.name, 'je')
        self.assertEqual(i.operands, [('c', 5), ('c', 7)])
        self.assertEqual(i.branch, (True, 4 + 3 - 2))
        self.assertEqual(i.length, 4)

    def test_long_form_variables_and_store(self):
        i = self.d([0x74 | 0x60, 0x01, 0x10, 0x00])   # add L1 G0 -> sp
        self.assertEqual((i.name, i.operands, i.store), ('add', [('v', 1), ('v', 16)], 0))

    def test_short_forms(self):
        self.assertEqual(self.d([0x95, 0x03]).operands, [('c', 3)])     # inc 3
        self.assertEqual(self.d([0xA6, 0x04]).operands, [('v', 4)])     # dec [L4]
        i = self.d([0x8D, 0x12, 0x34])                                   # print_paddr
        self.assertEqual((i.name, i.operands, i.length), ('print_paddr', [('c', 0x1234)], 3))
        self.assertEqual(self.d([0xB0]).name, 'rtrue')

    def test_jump_backwards(self):
        i = self.d([0] * 16 + [0x8C, 0xFF, 0xF5], 16)  # jump -11
        self.assertEqual(i.branch, (True, 19 - 11 - 2))

    def test_long_branch_negative_and_return_branches(self):
        i = self.d([0xA0, 0x01, 0x3F, 0xFF])          # jz L1 ?~(-1), 14-bit
        self.assertEqual(i.branch, (False, 4 - 1 - 2))
        self.assertEqual(self.d([0xA0, 0x01, 0xC1]).branch, (True, 'rtrue'))
        self.assertEqual(self.d([0xA0, 0x01, 0x40]).branch, (False, 'rfalse'))

    def test_inline_text(self):
        i = self.d([0xB2, 0x11, 0x22, 0x33, 0x44, 0x80, 0x00, 0xB0])
        self.assertEqual((i.name, i.length), ('print', 7))

    def test_variable_form(self):
        i = self.d([0xE0, 0x3F, 0x12, 0x34, 0x05])    # call 0x1234 -> L5
        self.assertEqual((i.name, i.operands, i.store), ('call', [('c', 0x1234)], 5))
        i = self.d([0xC1, 0x97, 0x00, 0x01, 0x02, 0xC2])  # je sp 1 2 ?(rtrue... +2)
        self.assertEqual((i.name, i.operands), ('je', [('v', 0), ('c', 1), ('c', 2)]))
        i = self.d([0xE8, 0xBF, 0x03])                # push L3
        self.assertEqual((i.name, i.operands), ('push', [('v', 3)]))

    def test_bad_data_raises(self):
        for bs in ([0x00, 0x01, 0x02],        # 2OP 0
                   [0xBE, 0x00],              # extended form
                   [0x88, 0x00, 0x00],        # 1OP 8, not V3
                   [0xF0, 0xFF],              # VAR 16, not V3
                   [0x95],                    # runs past the end
                   [0xB2, 0x11, 0x22],        # text with no end
                   [0xAC, 0x01]):             # jump through a variable
            with self.subTest(bs=bs), self.assertRaises(DecodeError):
                self.d(bs)
        with self.assertRaises(DecodeError):
            self.d([0xB0], 5)


# A story with one ordinary routine, LOOP (0x10), and one helper,
# ZGETPT (0x20):
#   0x10 dec 3            (L3)
#   0x12 push L3
#   0x15 jl sp 0 ?~0x1A
#   0x19 rtrue
#   0x1A jump 0x10
#   0x20 rfalse           (ZGETPT)
def story(push_var=3, cmp_op=0x02):
    s = bytearray(0x30)
    s[0x10:0x12] = bytes([0x96, 0x03])
    s[0x12:0x15] = bytes([0xE8, 0xBF, push_var])
    s[0x15:0x19] = bytes([0x40 | cmp_op, 0x00, 0x00, 0x43])
    s[0x19] = 0xB0
    s[0x1A:0x1D] = bytes([0x8C, 0xFF, 0xF5])
    s[0x20] = 0xB1
    return bytes(s)


DBG = ('<routine><identifier>LOOP</identifier><value>8</value>'
       '<address>16</address><byte-count>16</byte-count></routine>'
       '<routine><identifier>ZGETPT</identifier><value>16</value>'
       '<address>32</address><byte-count>1</byte-count></routine>')
PCS = {0x10: 5, 0x12: 5, 0x15: 5, 0x19: 1, 0x1A: 4, 0x20: 7}


class Attribute(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.dbg = os.path.join(self.dir.name, 'gameinfo.dbg')
        with open(self.dbg, 'w') as f:
            f.write(DBG)

    def tearDown(self):
        self.dir.cleanup()

    def test_patterns_and_routines(self):
        c = analyse.attribute(story(), PCS, analyse.routines(self.dbg))
        self.assertEqual(c['counter'], 10)        # push and jl, 5 times each
        self.assertEqual(c['loop exit'], 4)       # the jump back
        self.assertEqual(c['helpers'], 7)
        self.assertEqual(c[('routine', 'LOOP')], 20)
        self.assertEqual(c[('routine', 'ZGETPT')], 7)
        self.assertEqual(c['unmatched counter'], 0)

    def test_without_routines(self):
        c = analyse.attribute(story(), PCS)
        self.assertEqual((c['counter'], c['loop exit'], c['helpers']), (10, 4, 0))

    def test_counts_that_differ_are_not_counted(self):
        pcs = {**PCS, 0x12: 4}
        c = analyse.attribute(story(), pcs)
        self.assertEqual((c['counter'], c['unmatched counter']), (0, 1))

    def test_another_variable_is_not_the_pattern(self):
        c = analyse.attribute(story(push_var=4), PCS)
        self.assertEqual((c['counter'], c['unmatched counter']), (0, 0))

    def test_the_wrong_compare_is_not_the_pattern(self):
        c = analyse.attribute(story(cmp_op=0x03), PCS)   # dec with jg
        self.assertEqual(c['counter'], 0)

    def test_inside_a_helper_counts_once(self):
        dbg = DBG.replace('LOOP', 'ZWORD_BYTE')
        with open(self.dbg, 'w') as f:
            f.write(dbg)
        c = analyse.attribute(story(), PCS, analyse.routines(self.dbg))
        self.assertEqual((c['helpers'], c['counter'], c['loop exit']), (27, 0, 0))

    def test_an_address_that_is_no_instruction(self):
        with self.assertRaises(DecodeError):
            analyse.attribute(story(), {**PCS, 0x00: 1})   # 2OP 0


class Report(unittest.TestCase):
    """report() for a port with more, as many and fewer instructions."""
    def counts(self, counter=10, loop=4, helpers=7):
        from collections import Counter
        pc = Counter({'counter': counter, 'loop exit': loop, 'helpers': helpers,
                      ('routine', 'LOOP'): 20, ('routine', 'ZGETPT'): helpers})
        return Counter({'jump': 2}), Counter({'jump': 6}), Counter(), pc

    def test_more(self):
        oops, pops, oc, pc = self.counts()
        r = analyse.report(100, 142, oops, pops, oc, pc)
        self.assertIn('original 100, port 142 (x1.42), port less original +42', r)
        self.assertIn('estimated by cause', r)
        self.assertIn('        10  23.8%  counter tests', r)
        self.assertIn('         4   9.5%  loop exits', r)
        self.assertIn('        21  50.0%  the rest', r)

    def test_equal(self):
        oops, pops, oc, pc = self.counts()
        r = analyse.report(100, 100, oops, pops, oc, pc)
        self.assertIn('original 100, port 100 (x1.00), port less original +0', r)
        self.assertIn('as many instructions as the original', r)
        self.assertIn('no extra instructions to divide', r)
        self.assertIn('        10  counter tests', r)
        self.assertNotIn('the rest', r)

    def test_fewer(self):
        oops, pops, oc, pc = self.counts()
        r = analyse.report(100, 80, oops, pops, oc, pc)
        self.assertIn('original 100, port 80 (x0.80), port less original -20', r)
        self.assertIn('20 fewer instructions than the original', r)
        self.assertIn('no extra instructions to divide', r)
        self.assertNotIn('%  counter tests', r)

    def test_nothing_run(self):
        oops, pops, oc, pc = self.counts()
        r = analyse.report(0, 0, oops, pops, oc, pc)
        self.assertIn('no ratio: the original ran nothing', r)


class Profile(unittest.TestCase):
    def load(self, text):
        with tempfile.NamedTemporaryFile('w', suffix='.prof', delete=False) as f:
            f.write(text)
        try:
            return analyse.load_profile(f.name)
        finally:
            os.unlink(f.name)

    def test_good(self):
        pcs, ops = self.load('z16-count 1\nop 149 3\npc 16 2\npc 18 1\nend 3\n')
        self.assertEqual((pcs, ops), ({16: 2, 18: 1}, {149: 3}))

    def test_bad(self):
        for text in ('',
                     'op 1 1\npc 1 1\nend 1\n',                      # no header
                     'z16-count 1\nop 1 1\npc 1 1\n',               # no end
                     'z16-count 1\nop 1 2\npc 1 1\nend 1\n',        # counts differ
                     'z16-count 1\nop 1 1\npc 1 1\nend 2\n',        # total differs
                     'z16-count 1\nop 1 1\npc x 1\nend 1\n',        # junk
                     'z16-count 1\nop 1 1\npc 1 1\nend 1\npc 2 1\n'):  # after end
            with self.subTest(text=text), self.assertRaises(analyse.ProfileError):
                self.load(text)


if __name__ == '__main__':
    unittest.main()

"""A Z-machine Version 3 instruction decoder, for m2/profile/analyse.py.

decode(story, addr) -> Instruction(name, operands, store, branch, length)

  operands  a list of ('c', value) for a constant and ('v', number) for a
            variable (0 the stack, 1-15 locals, 16- globals)
  store     the variable number stored to, or None
  branch    (on_true, target) for a branch, target an address or 'rtrue'
            or 'rfalse'; (True, address) for jump; None otherwise
  length    the instruction's length in bytes, inline text included

Anything that is not a V3 instruction (an opcode V3 does not have, the
extended form, bytes past the end of the story) raises DecodeError, so
bad data stops the analysis instead of distorting its counts.
"""
from collections import namedtuple

TWO = {1: 'je', 2: 'jl', 3: 'jg', 4: 'dec_chk', 5: 'inc_chk', 6: 'jin',
       7: 'test', 8: 'or', 9: 'and', 10: 'test_attr', 11: 'set_attr',
       12: 'clear_attr', 13: 'store', 14: 'insert_obj', 15: 'loadw',
       16: 'loadb', 17: 'get_prop', 18: 'get_prop_addr',
       19: 'get_next_prop', 20: 'add', 21: 'sub', 22: 'mul', 23: 'div',
       24: 'mod'}
ONE = {0: 'jz', 1: 'get_sibling', 2: 'get_child', 3: 'get_parent',
       4: 'get_prop_len', 5: 'inc', 6: 'dec', 7: 'print_addr',
       9: 'remove_obj', 10: 'print_obj', 11: 'ret', 12: 'jump',
       13: 'print_paddr', 14: 'load', 15: 'not'}
ZERO = {0: 'rtrue', 1: 'rfalse', 2: 'print', 3: 'print_ret', 4: 'nop',
        5: 'save', 6: 'restore', 7: 'restart', 8: 'ret_popped', 9: 'pop',
        10: 'quit', 11: 'new_line', 12: 'show_status', 13: 'verify'}
VAR = {0: 'call', 1: 'storew', 2: 'storeb', 3: 'put_prop', 4: 'sread',
       5: 'print_char', 6: 'print_num', 7: 'random', 8: 'push', 9: 'pull',
       10: 'split_window', 11: 'set_window', 19: 'output_stream',
       20: 'input_stream', 21: 'sound_effect'}
STORE = {'or', 'and', 'loadw', 'loadb', 'get_prop', 'get_prop_addr',
         'get_next_prop', 'add', 'sub', 'mul', 'div', 'mod', 'get_sibling',
         'get_child', 'get_parent', 'get_prop_len', 'load', 'not', 'call',
         'random'}
BRANCH = {'je', 'jl', 'jg', 'dec_chk', 'inc_chk', 'jin', 'test',
          'test_attr', 'jz', 'get_sibling', 'get_child', 'save', 'restore',
          'verify'}

Instruction = namedtuple('Instruction', 'name operands store branch length')


class DecodeError(ValueError):
    pass


def decode(s, a):
    if not 0 <= a < len(s):
        raise DecodeError('address %#x is outside the story' % a)
    p = a

    def byte():
        nonlocal p
        if p >= len(s):
            raise DecodeError('instruction at %#x runs past the end of the story' % a)
        p += 1
        return s[p - 1]

    def word():
        return byte() << 8 | byte()

    ops = []

    def operand(t):
        if t == 0:
            ops.append(('c', word()))
        elif t == 1:
            ops.append(('c', byte()))
        else:
            ops.append(('v', byte()))

    def name_of(table, n, form):
        if n not in table:
            raise DecodeError('%s opcode %d at %#x is not in V3' % (form, n, a))
        return table[n]

    o = byte()
    if o < 0x80:                                 # long form, 2OP
        name = name_of(TWO, o & 0x1f, '2OP')
        operand(2 if o & 0x40 else 1)
        operand(2 if o & 0x20 else 1)
    elif o < 0xc0:                               # short form
        t = (o >> 4) & 3
        if t == 3:
            if o == 0xbe:
                raise DecodeError('extended opcode at %#x is not in V3' % a)
            name = name_of(ZERO, o & 15, '0OP')
        else:
            name = name_of(ONE, o & 15, '1OP')
            operand(t)
    else:                                        # variable form
        name = name_of(TWO if o < 0xe0 else VAR, o & 0x1f,
                       '2OP' if o < 0xe0 else 'VAR')
        types = byte()
        for shift in (6, 4, 2, 0):
            t = (types >> shift) & 3
            if t == 3:
                break
            operand(t)
    store = byte() if name in STORE else None
    branch = None
    if name in BRANCH:
        b = byte()
        on = bool(b & 0x80)
        if b & 0x40:
            off = b & 0x3f
        else:
            off = (b & 0x3f) << 8 | byte()
            if off & 0x2000:
                off -= 0x4000
        branch = (on, {0: 'rfalse', 1: 'rtrue'}.get(off, p + off - 2))
    if name in ('print', 'print_ret'):
        while not word() & 0x8000:
            pass
    if name == 'jump':
        if ops[0][0] != 'c':
            raise DecodeError('jump at %#x takes its offset from a variable' % a)
        off = ops[0][1] - 0x10000 if ops[0][1] & 0x8000 else ops[0][1]
        branch = (True, p + off - 2)
    return Instruction(name, ops, store, branch, p - a)

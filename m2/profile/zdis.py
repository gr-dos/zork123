# Minimal Z-machine V3 instruction decoder, for m2/profile/analyse.py.
# decode(story, addr) -> (name, operands, store, branch, length)
TWO={1:'je',2:'jl',3:'jg',4:'dec_chk',5:'inc_chk',6:'jin',7:'test',8:'or',9:'and',10:'test_attr',11:'set_attr',12:'clear_attr',13:'store',14:'insert_obj',15:'loadw',16:'loadb',17:'get_prop',18:'get_prop_addr',19:'get_next_prop',20:'add',21:'sub',22:'mul',23:'div',24:'mod'}
ONE={0:'jz',1:'get_sibling',2:'get_child',3:'get_parent',4:'get_prop_len',5:'inc',6:'dec',7:'print_addr',9:'remove_obj',10:'print_obj',11:'ret',12:'jump',13:'print_paddr',14:'load',15:'not'}
ZERO={0:'rtrue',1:'rfalse',2:'print',3:'print_ret',4:'nop',5:'save',6:'restore',7:'restart',8:'ret_popped',9:'pop',10:'quit',11:'new_line',12:'show_status',13:'verify'}
VAR={0:'call',1:'storew',2:'storeb',3:'put_prop',4:'sread',5:'print_char',6:'print_num',7:'random',8:'push',9:'pull',10:'split_window',11:'set_window',19:'output_stream',20:'input_stream',21:'sound_effect'}
STORE={'or','and','loadw','loadb','get_prop','get_prop_addr','get_next_prop','add','sub','mul','div','mod','get_sibling','get_child','get_parent','get_prop_len','load','not','call','random'}
BRANCH={'je','jl','jg','dec_chk','inc_chk','jin','test','test_attr','jz','get_sibling','get_child','save','restore','verify'}
def decode(s,a):
    p=a; o=s[p]; p+=1; ops=[]
    def opnd(t):
        nonlocal p
        if t==0: v=('c',s[p]<<8|s[p+1]); p+=2
        elif t==1: v=('c',s[p]); p+=1
        else: v=('v',s[p]); p+=1
        ops.append(v)
    if o<0x80:
        name=TWO.get(o&31,'?'); opnd(2 if o&0x40 else 1); opnd(2 if o&0x20 else 1)
    elif o<0xc0:
        t=(o>>4)&3
        if t==3: name=ZERO.get(o&15,'?')
        else: name=ONE.get(o&15,'?'); opnd(t)
    else:
        name=(TWO if o<0xe0 else VAR).get(o&31,'?'); ts=s[p]; p+=1
        for i in (6,4,2,0):
            t=(ts>>i)&3
            if t==3: break
            opnd(t)
    st=None
    if name in STORE: st=s[p]; p+=1
    br=None
    if name in BRANCH:
        b=s[p]; p+=1; on=bool(b&0x80)
        if b&0x40: off=b&0x3f
        else:
            off=((b&0x3f)<<8)|s[p]; p+=1
            if off&0x2000: off-=0x4000
        tgt={0:'rfalse',1:'rtrue'}.get(off, p+off-2)
        br=(on,tgt)
    if name in('print','print_ret'):
        while True:
            w=s[p]<<8|s[p+1]; p+=2
            if w&0x8000: break
    if name=='jump':
        off=ops[0][1]; off=off-0x10000 if off&0x8000 else off
        br=(True,p+off-2)
    return name,ops,st,br,p-a

"Optional arguments: a call that leaves one out gets its default, one
that passes 0 gets 0, and a default of 0 before another default keeps
its place. A default may be an expression. APPLY of a routine also
gets its defaults."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<GLOBAL G 1>
<GLOBAL RV P>
<ROUTINE SHOW (A B C)
	<PRINTI " "> <PRINTN .A> <PRINTI ","> <PRINTN .B> <PRINTI ","> <PRINTN .C>>
<ROUTINE H (A "OPTIONAL" (B 7) (C 0) "AUX" (E 4))
	<SHOW .A .B .C> <PRINTI ","> <PRINTN .E> <CRLF>>
<ROUTINE K (A "OPTIONAL" (B 0) (C 5)) <SHOW .A .B .C> <CRLF>>
<ROUTINE M (A "OPTIONAL" (B <+ ,G 1>)) <SHOW .A .B 0> <CRLF>>
<ROUTINE P (A "OPTIONAL" (B 3)) <SHOW .A .B 0> <CRLF>>
<ROUTINE GO ()
	<H 1>
	<H 1 0>
	<H 1 2 3>
	<K 1>
	<K 1 2>
	<K 1 0 0>
	<M 1>
	<SETG G 8>
	<M 1>
	<M 1 0>
	<APPLY ,RV 5>
	<APPLY ,RV 5 6>
	<QUIT>>

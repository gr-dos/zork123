"Operands are evaluated left to right, as ZILCH compiles them (Inform 6
evaluates a call's arguments right to left)."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<GLOBAL G 1>
<GLOBAL TBL <TABLE 0 0 0>>
<ROUTINE THREE (A B C) <PRINTI " "> <PRINTN .A> <PRINTN .B> <PRINTN .C>>
<ROUTINE GO ("AUX" X)
	<PRINTI " "> <PRINTN <- <F 1> <F 2>>> <CRLF>
	<THREE <F 1> <F 2> <F 3>> <CRLF>
	<PRINTN <+ ,G <SETG G 5>>> <CRLF>
	<PUT ,TBL <F 1> <F 7>> <PRINTI " "> <PRINTN <GET ,TBL 1>> <CRLF>
	<SET X 2>
	<PRINTN <* .X <SET X 10>>> <CRLF>
	<PRINTN <- <F 9> <* <F 2> <F 3>>>> <CRLF>
	<COND (<EQUAL? <F 4> <F 5> <F 4>> <PRINTI " yes">)> <CRLF>
	<COND (<G? <F 3> <F 2>> <PRINTI " greater">)> <CRLF>
	<QUIT>>

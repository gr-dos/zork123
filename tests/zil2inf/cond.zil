"A COND used for its value: the value of the last form of the clause
taken, the value of its test when the clause is only a test, and false
when no clause is taken."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<ROUTINE V (N) <COND (<EQUAL? .N 1> 11) (<F .N>) (T <>)>>
<ROUTINE GO ("AUX" X)
	<SET X <COND (<F 0> 1) (<F 2>) (T 9)>> <PRINTI " "> <PRINTN .X> <CRLF>
	<SET X <COND (<F 0> 1) (<F 0> 2)>> <PRINTI " "> <PRINTN .X> <CRLF>
	<SET X <COND (<F 1> <F 5> <F 6>) (T 9)>> <PRINTI " "> <PRINTN .X> <CRLF>
	<PRINTI " "> <PRINTN <+ 1 <COND (<F 0> 10) (ELSE 20)>>> <CRLF>
	<SET X <COND (<F 1> <COND (<F 0> 3) (T 4)>)>> <PRINTI " "> <PRINTN .X> <CRLF>
	<PRINTN <V 1>> <PRINTI " "> <PRINTN <V 2>> <PRINTI " "> <PRINTN <V 0>> <CRLF>
	<QUIT>>

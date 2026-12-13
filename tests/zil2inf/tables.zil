"Table layouts as ZILCH makes them: words big-endian, bytes, a length
word first in an LTABLE, words and bytes mixed, negative numbers, a
table of one value, ITABLE, and PUT/PUTB into them."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<GLOBAL W <TABLE 1 -1 300>>
<GLOBAL B <TABLE (BYTE) 1 255 7>>
<GLOBAL L <LTABLE 4 5>>
<GLOBAL ONE <TABLE 5>>
<GLOBAL NEG <TABLE 0 -2 -1>>
<GLOBAL MIX <TABLE 1 #BYTE 2 #BYTE 3 4>>
<GLOBAL IT <ITABLE NONE 3>>
<GLOBAL PT <PTABLE 6 7>>
<ROUTINE WORDS (T N "AUX" (I 0))
	<REPEAT () <COND (<EQUAL? .I .N> <RETURN>)>
		<PRINTI " "> <PRINTN <GET .T .I>> <SET I <+ .I 1>>>
	<CRLF>>
<ROUTINE BYTES (T N "AUX" (I 0))
	<REPEAT () <COND (<EQUAL? .I .N> <RETURN>)>
		<PRINTI " "> <PRINTN <GETB .T .I>> <SET I <+ .I 1>>>
	<CRLF>>
<ROUTINE GO ()
	<WORDS ,W 3>
	<BYTES ,W 6>
	<BYTES ,B 3>
	<WORDS ,L 3>
	<WORDS ,ONE 1>
	<WORDS ,NEG 3>
	<BYTES ,MIX 6>
	<WORDS ,IT 3>
	<WORDS ,PT 2>
	<PUT ,W 1 42> <PUTB ,B 2 9> <PUT ,IT 2 -5>
	<WORDS ,W 3>
	<BYTES ,B 3>
	<WORDS ,IT 3>
	<QUIT>>

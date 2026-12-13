"Nested REPEATs: RETURN leaves the innermost, AGAIN starts it again,
and RTRUE and RFALSE return from the routine from inside both."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<ROUTINE DEEP (N "AUX" (I 0))
	<REPEAT ()
		<SET I <+ .I 1>>
		<REPEAT ()
			<COND (<EQUAL? .I .N> <RTRUE>)>
			<RETURN>>
		<COND (<G? .I 10> <RFALSE>)>>>
<ROUTINE GO ("AUX" (I 0) (J 0))
	<REPEAT ()
		<SET I <+ .I 1>>
		<COND (<G? .I 3> <RETURN>)>
		<SET J 0>
		<REPEAT ()
			<SET J <+ .J 1>>
			<COND (<G? .J .I> <RETURN>)
			      (<EQUAL? .J 2> <AGAIN>)>
			<PRINTI " "> <PRINTN .I> <PRINTN .J>>
		<PRINTI ";">>
	<CRLF>
	<PRINTN .I> <PRINTN <DEEP 5>> <PRINTN <DEEP 20>> <CRLF>
	<QUIT>>

"AND and OR stop at the first false or true value and give the value
they stopped at (AND the last one when none is false); in a COND they
are tests that do the same."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<ROUTINE GO ("AUX" X)
	<SET X <AND <F 1> <F 0> <F 2>>> <PRINTI " "> <PRINTN .X> <CRLF>
	<SET X <OR <F 0> <F 3> <F 4>>> <PRINTI " "> <PRINTN .X> <CRLF>
	<SET X <AND <F 1> <F 2>>> <PRINTI " "> <PRINTN .X> <CRLF>
	<SET X <OR <F 0> <F 0>>> <PRINTI " "> <PRINTN .X> <CRLF>
	<COND (<AND <F 1> <OR <F 0> <F 5>> <NOT <F 0>>> <PRINTI " a">)> <CRLF>
	<COND (<OR <AND <F 0> <F 9>> <F 6>> <PRINTI " b">)> <CRLF>
	<COND (<AND <F 1> <F 0> <F 7>> <PRINTI " c">) (T <PRINTI " not c">)> <CRLF>
	<QUIT>>

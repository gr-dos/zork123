"The least world zil2inf translates, for the fixtures: the globals the
V3 status line shows, a room, an object, a flag and one syntax."

<DIRECTIONS NORTH SOUTH>
<GLOBAL HERE 0>
<GLOBAL SCORE 0>
<GLOBAL MOVES 0>
<ROOM ROOM (DESC "Room") (FLAGS LIGHTBIT) (NORTH TO ROOM)>
<OBJECT THING (IN ROOM) (DESC "thing") (SYNONYM THING) (FLAGS TAKEBIT)>
<SYNTAX TAKE OBJECT = V-TAKE>
<ROUTINE V-TAKE () <RTRUE>>

"F prints its argument and returns it, to show when it is evaluated."
<ROUTINE F (N) <PRINTN .N> .N>

"An indirectly called routine with a default other than 0 cannot tell
a 0 passed by APPLY from an argument left out."

<VERSION ZIP>
<INSERT-FILE "PRELUDE">
<GLOBAL RV R>
<ROUTINE R ("OPTIONAL" (X 3)) <PRINTN .X>>
<ROUTINE GO ("AUX" (N 0)) <APPLY ,RV .N> <QUIT>>

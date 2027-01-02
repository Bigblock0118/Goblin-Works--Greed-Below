shader_type spatial;
// Wood, iron, copper, stone and rope of everything that is built, in one material, so a whole
// machine is one draw call. Worn.gd fills in the lists and tells each corner:
//   COLOR    how open it is (r), how rubbed (g), how sooty (b), and which material it is (a)
//   CUSTOM0  the tone of this one piece (r), mud (g), grease (b)
//   UV2      metres from the middle of its face (x), and from there to the worn edge (y)
#include "res://art/worn.gdshaderinc"

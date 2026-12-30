class_name Jelly
extends RefCounted
## Jöle maskenin renkleri: ad, renk, ışıltı (0..1).

const COLORS := [
	["gül yaprağı", Color("e88fa0"), 0.0],
	["mavi süsen", Color("7f9be0"), 0.0],
	["bal", Color("e8a63c"), 0.0],
	["matcha", Color("8fbf6a"), 0.0],
	["inci sütü", Color("efe6dc"), 0.45],
	["çilek", Color("e2475a"), 0.0],
	["taç altını", Color("d9a94a"), 1.0],
]


static func tint(index: int) -> Color:
	return Color(COLORS[index][1], COLORS[index][2])

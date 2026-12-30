class_name PeeledPiece
extends RefCounted
## Yüzden kopan maskenin kopyası: oyuncunun sürdüğü biçim ve onunla çıkan gözenekler.

var texture: ImageTexture
var bounds: Rect2
var pore_ids: PackedInt32Array
var pore_map: Texture2D


func _init(mask: MaskLayer, ids: PackedInt32Array, dots: Texture2D) -> void:
	texture = mask.copy_texture()
	bounds = mask.bounds()
	pore_ids = ids
	pore_map = dots

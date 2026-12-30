class_name PeeledPiece
extends RefCounted
## Yüzden kopan maskenin kopyası: oyuncunun sürdüğü biçim ve onunla çıkan gözenekler.

var texture: ImageTexture
var bounds: Rect2
var pore_ids: PackedInt32Array


func _init(mask: MaskLayer, ids: PackedInt32Array) -> void:
	texture = mask.copy_texture()
	bounds = mask.bounds()
	pore_ids = ids

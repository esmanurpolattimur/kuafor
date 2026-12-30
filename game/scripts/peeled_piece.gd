class_name PeeledPiece
extends RefCounted
## Yüzden kopan maskenin kopyası: oyuncunun sürdüğü biçim ve onunla çıkan gözenekler.

var texture: ImageTexture
var bounds: Rect2
var pore_ids: PackedInt32Array
var pore_map: Texture2D
var kind := MaskLayer.Kind.CHARCOAL
var tint: ImageTexture


func _init(mask: MaskLayer, ids: PackedInt32Array, dots: Texture2D) -> void:
	texture = mask.copy_texture()
	bounds = mask.bounds()
	kind = mask.kind
	tint = mask.copy_tint()
	pore_ids = ids
	pore_map = dots

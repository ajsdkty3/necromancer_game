extends Resource

@export var faces_left: bool = false
## 原始合图中的区域与轮廓；渲染时裁切，不改动源图。
@export var texture: Texture2D
@export var region: Rect2
@export var outline: PackedVector2Array
@export_range(0.1, 1.0) var display_scale: float = 1.0

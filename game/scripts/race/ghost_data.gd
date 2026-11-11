class_name GhostData
extends Resource
## Baked ghost run shipped with the game (see tools/bake_ghosts.gd): the "pace" rival shown until
## the player has a record of their own. Same layout as GhostRun.data.

@export var data: PackedFloat32Array = PackedFloat32Array()
@export var time_ms: int = 0

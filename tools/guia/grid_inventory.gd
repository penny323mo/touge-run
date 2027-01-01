extends RefCounted
## Shared by the skyline and road-shadow exports. The roofs around the
## start are now district geometry. Never accept an old library containing
## just the grid paint at those stations, or an incomplete light bake.
const GROUPS := {
	110:["GuiaPit",3], 111:["GuiaCrossing",4], 112:["GuiaStand",7], 113:["GuiaOceanus",6],
	114:["GuiaJaiAlai",3], 115:["GuiaPalace",3], 116:["GuiaInternational",7], 117:["GuiaTerminal",6],
	118:["GuiaSquare",2],
}


static func present(lib: MeshLibrary) -> bool:
	var count := {}
	for id in lib.get_item_list():
		var name := lib.get_item_name(id)
		if not name.is_empty() and lib.get_item_mesh(id) != null and lib.get_item_mesh(id).get_surface_count()>0:
			count[name]=count.get(name,0)+1
	for group: Array in GROUPS.values():
		var part: String = group[0]
		for k in group[1]:
			if count.get(part+str(k),0)!=1:
				push_error("Missing or duplicated Guia grid mesh "+part+str(k))
				return false
	return true

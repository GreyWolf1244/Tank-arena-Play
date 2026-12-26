class_name MeshyModel
extends RefCounted
## Tank visuals from an artist model (Daniel's Meshy AI GLBs), split into hull / turret / barrel
## by tools/split_tank_glb.py. Used when TankData.model_hull is set and the "Tank models" setting
## is Detailed (GameSettings); otherwise the tank shows its code-built model (every tank has one).
## Gameplay stays in code: hitboxes (ArmorZone plates), the collision box and
## the turret / gun pivots come from TankData as before, the model is only scaled onto them.
##
## One StandardMaterial3D per tank (albedo + ORM + normal map, no custom shader, no shadows)
## shared by the three parts, so a model tank is 3 draw calls plus its team-colour light strips.
## Team colour: team red gets the hue-swapped albedo (model_albedo_red: the blue paint turned
## red), and both teams carry thin emissive strips in Tank.TEAM_COLORS along the hull sides
## (they also brighten with abilities through Tank.set_glow).

static var _mesh_cache := {} ## glb path -> Mesh (shared by every tank using it)


static func mesh_from(path: String) -> Mesh:
	if path == "":
		return null
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var mesh: Mesh = null
	var res := load(path)
	if res is Mesh:
		mesh = res
	elif res is PackedScene:
		var root: Node = (res as PackedScene).instantiate()
		var stack: Array = [root]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				mesh = (n as MeshInstance3D).mesh
				break
			stack.append_array(n.get_children())
		root.free()
	if mesh == null:
		push_warning("MeshyModel: no mesh in %s" % path)
	_mesh_cache[path] = mesh
	return mesh


## True when the tank's data has a usable model (else Tank falls back to the code build).
static func available(d: TankData) -> bool:
	return d.model_hull != "" and d.model_turret != "" and ResourceLoader.exists(d.model_hull) and ResourceLoader.exists(d.model_turret)


static func material(d: TankData, team: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = d.model_albedo_red if team == 1 and d.model_albedo_red != null else d.model_albedo
	m.albedo_color = Color(1, 1, 1)
	if d.model_orm != null:
		m.roughness_texture = d.model_orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = d.model_orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.roughness = 1.0
		m.metallic = 1.0
	else:
		m.roughness = 0.6
	m.metallic_specular = 0.4
	if d.model_normal != null:
		m.normal_enabled = true
		m.normal_texture = d.model_normal
		m.normal_scale = 1.0
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Builds the model into the hull, turret and gun visual nodes (never touches gameplay nodes:
## the gun pivot and muzzle stay the code model's). Returns the materials Tank recolours:
## {body, trim, accent, meshes} (meshes: the instances, already added to the tree).
static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var d := tank.data
	var s := d.model_scale
	var mat := material(d, tank.team)
	var meshes: Array[MeshInstance3D] = []
	# Hull: slide the model so its turret ring sits right under the code turret pivot.
	var off := Vector3(0.0, 0.0, tank.turret.position.z - d.model_turret_ring.z * s) + d.model_offset
	meshes.append(_mi(hull, mesh_from(d.model_hull), off, s, mat))
	# Turret: its glb origin is the ring centre.
	var ring := d.model_turret_ring * s + off
	var tpos := ring - tank.turret.position
	meshes.append(_mi(turret, mesh_from(d.model_turret), tpos, s, mat))
	# Gun: the gameplay gun pivot and muzzle stay where the code model has them (both settings
	# shoot from the same point, so online host and clients agree). The barrel model hangs on
	# the gun at the model's trunnion (a few cm off the gameplay pivot, so it pitches with the
	# gun and recoils with GunVisual) and the muzzle flash moves to the drawn barrel's tip.
	if d.model_barrel != "" and ResourceLoader.exists(d.model_barrel):
		var bpos := tpos + d.model_trunnion * s - tank.gun.position
		# ModelGun sits at the model trunnion; Tank keeps it there as the gun pitches about the
		# gameplay pivot (Tank._sync_model_gun), so the drawn barrel turns about its own trunnion.
		var mg := Node3D.new()
		mg.name = "ModelGun"
		mg.position = bpos
		gun.add_child(mg)
		tank.set_model_gun(mg, bpos)
		var holder: Node3D = mg
		if d.model_drum:
			# Rotary barrels (HAMR-9): Tank.spin_drum turns this half a turn after each shot.
			var drum := Node3D.new()
			drum.name = "Drum"
			mg.add_child(drum)
			holder = drum
		meshes.append(_mi(holder, mesh_from(d.model_barrel), Vector3.ZERO, s, mat))
		if d.model_muzzle > 0.0:
			# Flash at the drawn tip (the code model's muzzle_offset belongs to its own barrels).
			var fx := Marker3D.new()
			fx.name = "FxMuzzle"
			fx.position = Vector3(0, 0, -d.model_muzzle * s - 0.1)
			mg.add_child(fx)
			tank.fx_muzzle = fx

	# Team colour light strips on both hull sides + rear lights (cheap: 2 materials, merged).
	var trim := MeshUtil.material(Tank.TEAM_COLORS[tank.team], 3.5, 0.3, 0.0)
	var tail := MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	var hs := d.model_hull_box * s # model hull size in metres (w, h, l)
	if hs != Vector3.ZERO:
		var sy := hs.y * d.model_strip_height
		for side: float in [-1.0, 1.0]:
			tank._add_box(hull, Vector3(0.05, 0.06, hs.z * 0.5), off + Vector3(side * (hs.x * 0.5 * d.model_strip_inset + 0.02), sy, hs.z * 0.02), trim)
			tank._add_box(hull, Vector3(0.3, 0.1, 0.05), off + Vector3(side * hs.x * 0.3, hs.y * 0.62, hs.z * 0.5 + 0.02), tail)
	return {"body": mat, "trim": trim, "accent": tail, "meshes": meshes}


static func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, s: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

class_name HeldLights
## Lanterns that something holds, as docs/art-style.md asks ("Placing things"): hung under a beam, set
## down on a crate, or on a spike in the rock. Each is [model, where its flame is, what it rests on].

const KINDS := {
	"lantern_hung": ["hung_lantern", Vector3(0, -0.1, 0) + Lanterns.FLAME * 1.15, "hung"],
	"lantern_set": ["set_lantern", Lanterns.SET_HOOK + Lanterns.FLAME, "on"],
	"lantern_spike": ["spike_lantern", Lanterns.SPIKE_HOOK + Lanterns.FLAME, "rock"],
}
const REACH := 6.0  # How far a spike looks for rock.


## One of them at `at`, turned `yaw` degrees. A spike goes on from there, the way it faces, to the
## rock: `solid` is World.land_distance. Its light is the child "Light".
static func make(kind: String, at: Vector3, yaw: float, bright: bool, solid: Callable) -> Node3D:
	var holder := Node3D.new()
	holder.basis = Basis(Vector3.UP, deg_to_rad(yaw))
	holder.position = at
	if kind == "lantern_spike":
		var way := holder.basis * Vector3.FORWARD
		var gone := 0.0
		while gone < REACH and float(solid.call(at + way * gone)) > 0.0:
			gone += 0.04
		holder.position = at + way * gone
	holder.set_meta("rests", KINDS[kind][2])
	var look := MeshInstance3D.new()
	look.mesh = Models.fitting(KINDS[kind][0])
	look.visibility_range_end = 160.0
	holder.add_child(look)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = KINDS[kind][1]
	light.light_color = Color(1.0, 0.72, 0.35)
	light.light_energy = 1.65 if bright else 0.55
	light.omni_range = 8.5 if bright else 4.5
	light.set_meta("base_energy", light.light_energy)
	holder.add_child(light)
	return holder


## What is wrong with how a placed thing rests, or "" when something holds it. `thing` has the meta
## "rests": "ground" (the default), "on" (on top of another thing), "hung" (under a beam) or "rock"
## (fixed to a rock face). Things with "rests" set to "" are not judged.
static func fault(thing: Node3D, solid: Callable) -> String:
	var at := thing.global_position
	match str(thing.get_meta("rests", "ground")):
		"ground":
			var gap := float(solid.call(at))
			if gap > 0.05:
				return "floats %.2f m over the ground" % gap
			if gap < -0.12:
				return "is sunk %.2f m into the ground" % -gap
		"rock":
			var gap := float(solid.call(at))
			if absf(gap) > 0.1:
				return "is %.2f m from the rock it should be fixed to" % gap
		"on":
			var hit := thing.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.06, at + Vector3.DOWN * 0.06))
			if hit.is_empty():
				return "has nothing under it"
			if at.y - float(hit.position.y) > 0.03:
				return "floats %.2f m over what it stands on" % (at.y - float(hit.position.y))
		"hung":
			var over := at + Vector3.UP * 0.05
			for other: Node in thing.get_parent().get_children():
				if other is MeshInstance3D and other != thing and ((other as MeshInstance3D).global_transform * (other as MeshInstance3D).mesh.get_aabb()).grow(0.05).has_point(over):
					return ""
			return "hangs from nothing"
	return ""

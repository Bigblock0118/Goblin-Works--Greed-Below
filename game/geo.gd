extends RefCounted
## Fixed site layout and box maths. No scene nodes, so the simulation can use it alone.

const SITE_SPACING := 200.0
const SITES := ["yard", "quarry", "grove"]
const SPAWNS := [Vector3(0, 0.1, 2), Vector3(200, 0.1, 12), Vector3(400, 0.1, 10)]
## Quarry floor area where a miner finds ore (local x/z).
const ORE_ZONE := Rect2(-8.0, -9.6, 16.0, 17.6)
## Diggable patches: local origin and size in 1 m cells. Fill may add two extra layers.
const PATCHES := {
	"yard": {"origin": Vector3(-14, 0, 2), "size": Vector3i(4, 2, 4)},
	"quarry": {"origin": Vector3(-15, 0, -2), "size": Vector3i(5, 3, 4)},
}
const WEBS := 12


static func origin(site: String) -> Vector3:
	return Vector3(SITES.find(site) * SITE_SPACING, 0, 0)


static func site_at(at: Vector3) -> String:
	return SITES[clampi(roundi(at.x / SITE_SPACING), 0, SITES.size() - 1)]


static func _box(at: Vector3, size: Vector3, tag := "", basis := Basis.IDENTITY) -> Dictionary:
	return {"xf": Transform3D(basis, at), "half": size / 2.0, "tag": tag}


static func static_boxes(site: String) -> Array[Dictionary]:
	var o := origin(site)
	var out: Array[Dictionary] = [_box(o + Vector3(0, -0.5, 0), Vector3(60, 1, 60), "ground")]
	if site == "yard":
		out.append(_box(o + Vector3(-7, 1, -8), Vector3(6, 2, 4), "ledge"))
		out.append(_box(o + Vector3(3, 1, -8), Vector3(6, 2, 4), "ledge"))
		# Steps up to the left ledge.
		var slope := atan(2.0 / 4.0)
		out.append(_box(o + Vector3(-7, 0.91, -4.05), Vector3(2, 0.2, 4.5), "steps", Basis(Vector3.RIGHT, slope)))
	elif site == "quarry":
		out.append(_box(o + Vector3(0, 6, -20), Vector3(32, 12, 20), "cliff"))
		# Shoulders on either side of the face.
		out.append(_box(o + Vector3(23.5, 4.5, -22), Vector3(15, 9, 16), "cliff"))
		out.append(_box(o + Vector3(25, 2, -11), Vector3(10, 4, 8), "cliff"))
		out.append(_box(o + Vector3(-23.5, 5, -21), Vector3(15, 10, 18), "cliff"))
		out.append(_box(o + Vector3(-25, 2.25, -9), Vector3(10, 4.5, 8), "cliff"))
		var slope := atan(12.0 / 18.0)
		out.append(_box(o + Vector3(13.5, 5.91, -1.05), Vector3(3, 0.2, 21.65), "ramp", Basis(Vector3.RIGHT, slope)))
	else:
		out.append(_box(o + Vector3(0, 0.5, 0), Vector3(2, 1, 1), "bench"))
		for i in WEBS:
			var at := Vector3(-11 + (i % 6) * 4.4, 0.6, -6 - (i / 6) * 5.0)
			out.append(_box(o + at, Vector3(0.8, 1.2, 0.8), "web:%d" % i))
	return out


## Separating-axis test for two oriented boxes. Touching does not count.
static func overlap(a: Transform3D, ah: Vector3, b: Transform3D, bh: Vector3, slack := 0.02) -> bool:
	var ha := ah - Vector3.ONE * slack
	var hb := bh - Vector3.ONE * slack
	var between := b.origin - a.origin
	var axes: Array[Vector3] = [a.basis.x, a.basis.y, a.basis.z, b.basis.x, b.basis.y, b.basis.z]
	for i in 3:
		for j in 3:
			var cross := a.basis[i].cross(b.basis[j])
			if cross.length_squared() > 0.000001:
				axes.append(cross.normalized())
	for axis in axes:
		var ra := absf(axis.dot(a.basis.x)) * ha.x + absf(axis.dot(a.basis.y)) * ha.y + absf(axis.dot(a.basis.z)) * ha.z
		var rb := absf(axis.dot(b.basis.x)) * hb.x + absf(axis.dot(b.basis.y)) * hb.y + absf(axis.dot(b.basis.z)) * hb.z
		if absf(between.dot(axis)) >= ra + rb:
			return false
	return true

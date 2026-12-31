# Renders the board model onto an egg-shaped band, in the hand-drawn style of
# TSToon. Each Tetris piece lying on the ball is drawn as one soft, rounded
# bar in its own pastel colour with an ink outline. Every cell is a rounded
# tile that the shader bends onto the curved shell; it is open and runs to
# the cell edge where the piece carries on into the next cell, so a piece has
# no seams inside it and only its own silhouette is rounded and inked.
# Neighbouring pieces stay distinct and each piece reads by its silhouette, as
# in the original. One MultiMesh per tile shape, coloured per instance,
# rebuilt whenever the board changes.
class_name TSBoardView
extends Node3D

const CORE_RADIUS := 3.0
const LAYER_H := 0.62
# Latitude is capped short of the poles. A full sphere squeezes cells to
# nothing at the caps; the original dodged this the same way, with shapes that
# never actually close over the top.
const LAT_SPAN := 1.02
const RIM_GAP := 0.05     # how far a piece stops short of its cell where it ends
const TILE_THICK := 0.88  # how much of its layer a tile fills, out from the core
# The ball is an egg: the grid is laid out on a sphere, then every point is
# pushed through egg(), which stretches it tall and tapers it toward the top.
# EGG_TALL is the height over the width; EGG_TAPER how much narrower the top
# half is than the bottom (0 = a plain ellipsoid).
const EGG_TALL := 1.22
const EGG_TAPER := 0.13
# The poles past LAT_SPAN hold no cells. Caps close them over -- scenery only,
# never part of the board -- so the ball reads as a whole egg and you cannot
# look in at the top and out at the bottom. Each cap is a dome level with the
# top of a fresh shell, a trim ring where it meets the band, and a wall under
# the trim down to the core, so digging the last row never opens a gap under
# the cap.
# The caps stand level with a fresh shell, however deep this ball is (see
# _cap_radius); they are rebuilt when a ball of another depth is loaded.
const CAP_TRIM := 0.07      # latitude the trim ring covers, in radians
## The caps are the egg's own shell, not play: a warm cream eggshell with soft
## brown speckles (CAP_SPECKLE), a far quieter colour than any piece's pastel
## and with a pattern no piece has, so they never read as something to tap.
## The trim ring where they meet the band is a toasty tan.
const CAP_COLOR := Color(0.99, 0.94, 0.84)
const CAP_TRIM_COLOR := Color(0.86, 0.68, 0.5)
const CAP_SPECKLE := Color(0.66, 0.48, 0.36)
const CAP_SPECKLES := 26          # per cap
## The caps change with the egg's difficulty (TSLevels.DIFFICULTIES, by
## index): [dome, band, speckles, the band's pattern]. Beginner is the plain
## cream eggshell above with its tan band; Intermediate sky blue, its band
## dotted white; Hard peach, its band striped; Expert lilac, its purple band
## studded gold; Extreme dark plum banded in gold, with a gold crown round the
## top and a ruby on it. Always speckled, so never a piece.
const CAP_STYLES := [
	[CAP_COLOR, CAP_TRIM_COLOR, CAP_SPECKLE, ""],
	[Color(0.84, 0.93, 1.0), Color(0.52, 0.72, 0.94), Color(0.42, 0.6, 0.86), "dots"],
	[Color(1.0, 0.87, 0.78), Color(0.95, 0.56, 0.44), Color(0.84, 0.44, 0.34), "stripes"],
	[Color(0.9, 0.84, 1.0), Color(0.66, 0.52, 0.92), Color(0.6, 0.48, 0.86), "studs"],
	[Color(0.4, 0.32, 0.46), Color(1.0, 0.76, 0.28), Color(1.0, 0.62, 0.36), "crown"],
	[Color(0.6, 0.62, 0.72), Color(0.34, 0.36, 0.48), Color(0.78, 0.8, 0.88), ""],   # BOSS_CAPS: the Shell Keeper's grey fur
]
const BOSS_CAPS := 5
const CAP_GOLD := Color(1.0, 0.8, 0.32)
const CAP_RUBY := Color(0.94, 0.3, 0.42)

# One colour per piece, in TSBoard.SHAPES order: soft pastels, kept far enough
# apart in hue to tell at a glance. The two lines keep the footage's pairing --
# yellow flat bars, green upright bars -- and blockers are pebble grey. The
# other pieces take the rest of the sweet-shop palette: the O square (from
# Intermediate) is sky blue, the plus (from Expert) strawberry pink and the
# capital-L piece lilac, the capital T tangerine.
# I flat, I upright, O, T, S, Z, J, L, blocker, plus.
const TYPE_COLORS := [
	Color(1.00, 0.83, 0.36),   # I flat: butter
	Color(0.50, 0.86, 0.56),   # I upright: mint
	Color(0.52, 0.80, 0.98),   # O: sky
	Color(1.00, 0.60, 0.28),   # T: tangerine
	Color(1.00, 0.66, 0.82),   # S (unused)
	Color(0.90, 0.30, 0.36),   # Z: cherry
	Color(0.56, 0.64, 0.98),   # J (unused)
	Color(0.74, 0.60, 0.95),   # L: lilac
	Color(0.74, 0.72, 0.78),   # blocker: pebble grey
	Color(1.00, 0.56, 0.72),   # plus: strawberry
	Color(1.00, 0.97, 0.88),   # Any Piece: cream (only ever in your hand)
	Color(0.58, 0.38, 0.26),   # tie-down: stake brown
	Color(0.26, 0.5, 0.54),    # geode: deep teal stone
	Color(1.0, 0.95, 0.83),    # Sleepy Twin: cream
	Color(1.0, 0.92, 0.93),    # Piggy Bank: porcelain, so it isn't taken for a pink piece
]
## An armoured blocker (TSBoard.armored): dark steel until a hit knocks the
## armour off and leaves it pebble grey.
const ARMOR_COLOR := Color(0.42, 0.45, 0.58)
## ...and a mini square of that pebble grey sits raised in its middle, so the
## two layers read at a glance: steel outside, the plain blocker within.
const ARMOR_STUD_GAP := 0.27    # inset of the mini square on each side of its cell
const ARMOR_STUD_RISE := 0.12   # how far it stands proud of the steel, in layers
## A tie-down wears one cream pip per layer left, in a row, raised like the
## armour's mini square: count them for the hits it still needs.
const TIE_PIP_GAP := 0.38        # a pip's inset on each side of a cell: 0.24 across
const TIE_PIP_SPACING := 0.28
const TIE_PIP_COLOR := Color(1.0, 0.93, 0.78)
## A geode's dots are crystals, pale aqua, one per hit to go, spread along the stone.
const GEODE_PIP_COLOR := Color(0.82, 1.0, 0.98)
const GEODE_PIP_SPACING := 0.42
## Creeping vines: a wrapped piece is tinted toward the vine and carries two
## leaves on each cell; cut ones fly off as leaf-green shards.
const VINE_GREEN := Color(0.24, 0.44, 0.2)    # the stem, dark enough to show on the mint upright too
const VINE_LEAF := Color(0.62, 0.86, 0.42)
const VINE_TINT := 0.3
## Ladybugs (TSBoard.bugs): little models that sit on their pieces and crawl.
## The Sleepy Twins (TSBoard.twins): cream 2x2 blocks with a face, a nightcap, and
## a gold dot for each drop one stays awake.
const TWIN_CREAM := Color(1.0, 0.95, 0.83)
const TWIN_FACE := 1.7      # its face, in cells
const TWIN_INK := Color(0.27, 0.2, 0.3)
const TWIN_CAP := Color(0.36, 0.55, 0.93)
const TWIN_GOLD := Color(1.0, 0.76, 0.2)
## The Piggy Bank (TSBoard.pigs): a porcelain 2x2 block with a pig's head, cracking
## as it is hit, and a badge counting the drops before it leaves.
const PIG_PINK := Color(1.0, 0.72, 0.8)
const PIG_DARK := Color(0.93, 0.47, 0.6)
const BUG_RED := Color(0.93, 0.24, 0.22)
const BUG_BLACK := Color(0.17, 0.14, 0.2)
const BUG_CRAWL := 0.5      # seconds from one piece to the next
const BUG_WAIT := 0.25      # after the drop, before it sets off
## Lock & key: a gold padlock (a stud, with a dark keyhole on it) on each
## padlocked blocker; a gold emblem on the key piece once it shows, and a
## glint on top of the stack above it while it is still buried.
const LOCK_GOLD := Color(1.0, 0.78, 0.28)
const LOCK_HOLE := Color(0.27, 0.16, 0.19)
const KEY_GOLD := Color(1.0, 0.86, 0.36)
const KEY_GLINT := Color(1.0, 0.93, 0.62)
## Prisms: the stone glassy, half way to white in its colour, with a gem of the
## colour itself and a glint on top. Fog: whatever is under it shows grey, with
## a soft cloud of white puffs over it.
const PRISM_GLASS := 0.55
const FOG_GREY := Color(0.9, 0.91, 0.95)
const FOG_PUFF := Color(0.98, 0.98, 1.0)
## The Shell Keeper's weak spots (TSBoard.boss_spots): a glowing coral eye on
## the grey, a white glint in it.
const BOSS_SPOT := Color(1.0, 0.36, 0.42)
const BOSS_GLINT := Color(1.0, 0.95, 0.9)
## A blast piece (TSBoard.charged): a little round bomb on it, a spark on top.
const BLAST_BOMB := Color(0.3, 0.26, 0.36)
const BLAST_SPARK := Color(1.0, 0.62, 0.22)
## Tie-down chains (see _build_tie_wires): steel links, each a torus
## stretched along the chain, every other one turned a quarter round.
const CHAIN_COLOR := Color(0.68, 0.72, 0.8)
const CHAIN_LINK_INNER := 0.055
const CHAIN_LINK_OUTER := 0.15
const CHAIN_LINK_STRETCH := 1.45
const CHAIN_SPACING := 0.3      # link to link, so they overlap like a chain's
const CHAIN_STRAP_AT := 0.31     # the two straps on a tie-down: this far either side of its pips (cells)
const CHAIN_LOOP_GAP := 1.04     # the loops round the critter sit just off its skin
const CHAIN_BELT_DROP := 0.42    # the belt round its tummy: this far down (of its radius)

var board: TSBoard
var max_radius := CORE_RADIUS   # outermost occupied layer, used to frame the camera

var _tile_sets := {}   # tile shape key -> MultiMeshInstance3D
var _studs: MultiMeshInstance3D   # the mini squares on armoured blockers
var _spot_studs: MultiMeshInstance3D   # the Keeper's weak spots: their own, so they can glow and pulse
var _spot_pulse: Tween
var _pips: MultiMeshInstance3D    # the layer pips on tie-downs
var _fx_root: Node3D
var _fx_rng := RandomNumberGenerator.new()
var _wires: MultiMeshInstance3D   # every tie-down chain link: straps, chains in, loops round the critter
var critter_scale := 1.0   # the critter's size (the game sets it), for the loops round it
var boss_face: Node3D       # the Shell Keeper's wolf face (eyes and ears up top, paws below), turned to the camera by the game
var _upper_jaw: Node3D      # the top teeth, which lift as the beaten Keeper opens its jaws
var _lower_jaw: Node3D      # and the bottom ones, which drop
var _eye_parts: Array = []  # the eyes, pupils and brows, hidden when it is knocked out
var _x_eyes: Array = []     # the X eyes it shows then
var _boss_eyes: Array = []  # the eyes' materials, red once it is angry
## Plates on the board not drawn yet: the Keeper's rubble while it is still in
## the air (drop_rubble), so it appears as it lands.
var hidden_plates := {}
var _twins := {}           # a twin's piece id -> its face
var _pigs := {}            # a pig's piece id -> its head
var _bugs := {}            # a ladybug's number -> its model
var _caps: Array = []      # the cap meshes, rebuilt for a ball of another depth
var _caps_depth := -1
## Which CAP_STYLES the caps wear (the game sets it to the difficulty, then rebuilds).
var cap_style := 0
var _caps_style := -1


func setup(b: TSBoard) -> void:
	board = b
	_fx_root = Node3D.new()
	add_child(_fx_root)
	_build_caps()


func _cap_radius() -> float:
	return CORE_RADIUS + board.shell_depth * LAYER_H + 0.04


## The caps are the egg's shell, in its difficulty's colours (CAP_STYLES), and
## stand level with the top of a fresh shell of this ball's depth.
func _build_caps() -> void:
	for mi in _caps:
		(mi as Node).queue_free()
	_caps.clear()
	_caps_depth = board.shell_depth
	_caps_style = cap_style
	var look: Array = CAP_STYLES[clampi(cap_style, 0, CAP_STYLES.size() - 1)]
	var cap_r := _cap_radius()
	if boss_face != null:
		boss_face.queue_free()
		boss_face = null
	if board.boss_max > 0:
		_build_boss_face(cap_r)
	var dome_mat := make_material(look[0], 1.0)
	var trim_mat := make_material(look[1], 1.0, 0.0, false)
	var wall_mat := make_material((look[1] as Color).darkened(0.25), 1.0, 0.0, false)
	var speck_mat := make_material(look[2], 1.0, 0.0, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1712   # the same speckles on every egg
	var outward := func(p: Vector3) -> Vector3: return p
	for side in [1.0, -1.0]:
		var s: float = side
		var edge := LAT_SPAN * s
		# Dome: from just inside the trim up to the pole.
		var dome := func(u: float, v: float) -> Vector3:
			return _sphere_dir(u * TAU, lerpf(edge + CAP_TRIM * 0.5 * s, PI * 0.5 * s, v)) * cap_r
		_add_cap_part(dome, outward, 64, 14, dome_mat)
		# Speckles over the dome, pressed flat on it, like a real egg's.
		for k in CAP_SPECKLES:
			var theta := rng.randf() * TAU
			var phi := lerpf(edge + CAP_TRIM * 1.6 * s, PI * 0.5 * s, sqrt(rng.randf()) * 0.92)
			var at := egg(_sphere_dir(theta, phi) * (cap_r + 0.015))
			var dot := MeshInstance3D.new()
			var sm := SphereMesh.new()
			var r := rng.randf_range(0.1, 0.2)
			sm.radius = r
			sm.height = r * 2.0
			sm.radial_segments = 10
			sm.rings = 5
			dot.mesh = sm
			dot.material_override = speck_mat
			dot.position = at
			var up := at.normalized()
			var across := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
			dot.basis = Basis(across * rng.randf_range(1.0, 1.6), up * 0.25, across.cross(up))   # flat along the shell
			add_child(dot)
			_caps.append(dot)
		# Trim: a ring standing a little proud of the dome, over the band's edge.
		var trim := func(u: float, v: float) -> Vector3:
			return _sphere_dir(u * TAU, lerpf(edge - 0.01 * s, edge + CAP_TRIM * s, v)) * (cap_r + 0.06)
		if str(look[3]) == "stripes":
			# The band in segments, every other one lighter.
			var light_mat := make_material((look[1] as Color).lerp(Color(1.0, 0.97, 0.92), 0.75), 1.0, 0.0, false)
			for seg in 16:
				var seg_trim := func(u: float, v: float) -> Vector3:
					return trim.call((float(seg) + u) / 16.0, v)
				_add_cap_part(seg_trim, outward, 4, 2, trim_mat if seg % 2 == 0 else light_mat)
		else:
			_add_cap_part(trim, outward, 64, 2, trim_mat)
		_cap_band_pattern(str(look[3]), edge, s, cap_r)
		# Wall: the band's end face, from the core out to the trim, facing the
		# equator (where you look from when you dig the last row out).
		var wall := func(u: float, v: float) -> Vector3:
			return _sphere_dir(u * TAU, edge) * lerpf(CORE_RADIUS * 0.98, cap_r + 0.06, v)
		var toward_equator := func(p: Vector3) -> Vector3:
			var theta := atan2(p.x, p.z)
			return -s * Vector3(-sin(edge) * sin(theta), cos(edge), -sin(edge) * cos(theta))
		_add_cap_part(wall, toward_equator, 64, 3, wall_mat)


## A band's pattern (CAP_STYLES): white dots or gold studs round it, or for
## Extreme a gold crown of points just above it and a ruby at the pole.
func _cap_band_pattern(kind: String, edge: float, s: float, cap_r: float) -> void:
	var mid := edge + CAP_TRIM * 0.5 * s
	match kind:
		"dots":
			for k in 18:
				_cap_bead(_sphere_dir(TAU * k / 18.0, mid) * (cap_r + 0.08), 0.09, Color(1, 1, 1), 0.35)
		"studs":
			for k in 22:
				_cap_bead(_sphere_dir(TAU * (k + 0.5) / 22.0, mid) * (cap_r + 0.08), 0.1, CAP_GOLD, 0.7)
		"crown":
			for k in 22:
				_cap_bead(_sphere_dir(TAU * (k + 0.5) / 22.0, mid) * (cap_r + 0.08), 0.07, CAP_RUBY if k % 2 == 0 else Color(1, 1, 1), 0.7)
			var gold := make_material(CAP_GOLD, 1.0, 0.0, false)
			for k in 12:
				var foot := _sphere_dir(TAU * k / 12.0, edge + CAP_TRIM * 1.6 * s) * cap_r
				var spike := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.16
				cone.height = 0.42
				cone.radial_segments = 8
				cone.rings = 1
				spike.mesh = cone
				spike.material_override = gold
				var up := egg(foot).normalized()
				var across := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
				spike.basis = Basis(across, up, across.cross(up))
				spike.position = egg(foot) + up * 0.16
				add_child(spike)
				_caps.append(spike)
			_cap_bead(Vector3(0, cap_r * s, 0), 0.24, CAP_RUBY, 1.0)


## A little round bead on a cap at sphere point `p`, `r` across, flattened to `flat` against the shell.
func _cap_bead(p: Vector3, r: float, colour: Color, flat: float) -> void:
	var at := egg(p)
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	dot.mesh = sm
	dot.material_override = make_material(colour, 1.0, 0.0, false)
	var up := at.normalized()
	var across := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	dot.basis = Basis(across, up * flat, across.cross(up))
	dot.position = at
	add_child(dot)
	_caps.append(dot)


static func _sphere_dir(theta: float, phi: float) -> Vector3:
	return Vector3(cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta))


# One piece of a cap: a grid over (u, v) in [0, 1]^2, where `point` gives each
# grid point on the sphere the board is laid out on and `facing` which way
# its visible side points there. Points go through egg() like every cell does.
func _add_cap_part(point: Callable, facing: Callable, nu: int, nv: int, material: Material) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var h := 0.001
	for j in nv + 1:
		for i in nu + 1:
			var u := float(i) / float(nu)
			var v := float(j) / float(nv)
			var p: Vector3 = point.call(u, v)
			var du := egg(point.call(u + h, v)) - egg(point.call(u - h, v))
			var dv := egg(point.call(u, v + h)) - egg(point.call(u, v - h))
			var n := du.cross(dv)
			var want: Vector3 = facing.call(p)
			if n.length() < 0.000001:
				n = want   # at the pole the grid pinches to a point
			n = n.normalized()
			if n.dot(want) < 0.0:
				n = -n
			verts.append(egg(p))
			normals.append(n)

	var indices := PackedInt32Array()
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			var quad := [a, a + 1, a + nu + 2, a + nu + 1]
			for tri in [[quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]]:
				var t0: int = tri[0]
				var t1: int = tri[1]
				var t2: int = tri[2]
				# Godot's front faces wind clockwise as seen, so the geometric
				# normal must point away from the side that shows.
				var fn := (verts[t1] - verts[t0]).cross(verts[t2] - verts[t0])
				if fn.dot(normals[t0] + normals[t1] + normals[t2]) > 0.0:
					indices.append_array([t0, t2, t1])
				else:
					indices.append_array([t0, t1, t2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	add_child(mi)
	_caps.append(mi)


# A hand-drawn material (see TSToon): `glow` makes it shine, and a solid one
# gets an ink outline unless `outline` is off.
static func make_material(c: Color, alpha := 1.0, glow := 0.0, outline := true, bent := false) -> ShaderMaterial:
	return TSToon.material(c, alpha, glow, false, outline, bent)


## Tie-downs are chained, so they read at a glance: two steel chain straps
## across each tie-down (above and below its pips), a chain from it straight
## in to the critter, and a loop of chain wrapped round the critter for every
## tie-down still standing, through the point its chain comes in. All of it
## sits inside the egg like anything else, so the straps show on the shell and
## the rest shows where the shell is dug away; each tie-down's share goes the
## moment it breaks.
func _build_tie_wires() -> void:
	if _wires == null:
		_wires = MultiMeshInstance3D.new()
		_wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var link := TorusMesh.new()
		link.inner_radius = CHAIN_LINK_INNER
		link.outer_radius = CHAIN_LINK_OUTER
		link.rings = 12
		link.ring_segments = 6
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = link
		_wires.multimesh = mm
		_wires.material_override = TSToon.material(CHAIN_COLOR, 1.0, 0.05)
		add_child(_wires)
	var links: Array[Transform3D] = []
	var critter_r := CORE_RADIUS * 0.99 * critter_scale
	for id in board.ties:
		var cell: Vector2i = board.plate_cols[id][0]
		var t := cell_transform(cell.x, cell.y, float(board.depth_of(id)))
		var out := t.basis.y.normalized()
		var east := t.basis.x.normalized()
		var south := t.basis.z.normalized()
		# The straps: across the stake's top, a little proud of it.
		var top := t.origin + t.basis.y * 0.5 + out * CHAIN_LINK_OUTER * 0.4
		var half_w := t.basis.x.length() * 0.5
		for v: float in [-CHAIN_STRAP_AT, CHAIN_STRAP_AT]:
			var mid := top + t.basis.z * v
			_chain_links(links, mid - east * half_w, mid + east * half_w, out)
		# The chain in to the critter, and the loop round it.
		var dir := t.origin.normalized()
		_chain_links(links, t.origin, dir * critter_r * CHAIN_LOOP_GAP, south)
		var axis := dir.cross(Vector3.UP)
		if axis.length() < 0.2:
			axis = dir.cross(Vector3.RIGHT)
		axis = axis.normalized()
		_chain_loop(links, dir, dir.cross(axis), critter_r * CHAIN_LOOP_GAP)
	# While any tie-down stands, a belt of chain round the critter's tummy too
	# (below its face, which sits about its middle).
	if not board.ties.is_empty():
		var br := critter_r * CHAIN_LOOP_GAP * 1.01
		_chain_loop(links, Vector3.RIGHT, Vector3.BACK, br * sqrt(1.0 - CHAIN_BELT_DROP * CHAIN_BELT_DROP), Vector3.DOWN * br * CHAIN_BELT_DROP)
	var mm: MultiMesh = _wires.multimesh
	mm.instance_count = links.size()
	for i in links.size():
		mm.set_instance_transform(i, links[i])


## A loop of chain of radius `r` round `centre`, in the plane of unit
## vectors `u` and `v` (at right angles).
func _chain_loop(links: Array[Transform3D], u: Vector3, v: Vector3, r: float, centre := Vector3.ZERO) -> void:
	var axis := u.cross(v)
	var n := maxi(int(TAU * r / CHAIN_SPACING), 12)
	for k in n:
		var a := TAU * float(k) / float(n)
		var p := (u * cos(a) + v * sin(a)) * r
		var along := (-u * sin(a) + v * cos(a)).normalized()
		_place_link(links, centre + p, along, axis if k % 2 == 0 else p.normalized())


## Links of chain from `a` to `b`, every other one turned a quarter round,
## the first lying flat against `flat`.
func _chain_links(links: Array[Transform3D], a: Vector3, b: Vector3, flat: Vector3) -> void:
	var d := b - a
	var n := maxi(int(d.length() / CHAIN_SPACING), 1)
	var along := d.normalized()
	var flat_n := (flat - along * flat.dot(along)).normalized()
	var other := along.cross(flat_n)
	for k in n:
		var p := a + d * ((float(k) + 0.5) / float(n))
		_place_link(links, p, along, flat_n if k % 2 == 0 else other)


## One link at `p`, stretched along `along`, its hole facing `normal`.
func _place_link(links: Array[Transform3D], p: Vector3, along: Vector3, normal: Vector3) -> void:
	var n := (normal - along * normal.dot(along)).normalized()
	var x := along * CHAIN_LINK_STRETCH
	var z := along.cross(n)
	links.append(Transform3D(Basis(x, n, z), p))


# Places a unit-sized mesh at (col, row, depth): local +Y points out of the
# ball, +X follows longitude (next column), -Z is up the ball (next row). The
# cell is worked out on a sphere -- width tapering with cos(phi) so rows stay
# flush toward the caps -- then carried onto the egg, basis and all, so tiles
# still meet edge to edge after the stretch.
static func cell_transform(c: int, r: int, depth: float) -> Transform3D:
	var theta := TAU * (float(c) + 0.5) / float(TSBoard.COLS)
	var phi := lerpf(-LAT_SPAN, LAT_SPAN, (float(r) + 0.5) / float(TSBoard.ROWS))
	var radius := CORE_RADIUS + (depth + 0.5) * LAYER_H

	var up := Vector3(cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta))
	var east := Vector3(cos(theta), 0.0, -sin(theta))
	var south := east.cross(up)   # keeps the basis right-handed

	var cell_w := radius * cos(phi) * TAU / float(TSBoard.COLS)
	var cell_h := radius * (2.0 * LAT_SPAN / float(TSBoard.ROWS))

	var at := up * radius
	var basis := Basis(
		_egg_push(at, east * cell_w), _egg_push(at, up * (LAYER_H * TILE_THICK)), _egg_push(at, south * cell_h)
	)
	return Transform3D(basis, egg(at))


# Sphere space to egg space. It depends only on the direction, scaled by the
# length, so each layer of the shell is the same egg at a larger size.
static func egg(p: Vector3) -> Vector3:
	var r := p.length()
	if r < 0.00001:
		return p
	var k := 1.0 - EGG_TAPER * (p.y / r)
	return Vector3(p.x * k, p.y * EGG_TALL, p.z * k)


# Carries a small offset `v` at sphere point `p` into egg space (the
# derivative of egg() along v), so a tile keeps meeting its neighbours.
static func _egg_push(p: Vector3, v: Vector3) -> Vector3:
	var h := 0.001
	return (egg(p + v * h) - egg(p - v * h)) / (2.0 * h)


# Egg space back to sphere space: the inverse of egg(). Longitude is
# untouched; the latitude is found by bisection, since the egg's outline
# angle climbs steadily with it.
static func egg_inverse(q: Vector3) -> Vector3:
	var h := Vector2(q.x, q.z).length()
	if h < 0.00001 and absf(q.y) < 0.00001:
		return q
	var want := atan2(q.y, h)
	var lo := -PI * 0.5
	var hi := PI * 0.5
	for _i in 40:
		var mid := (lo + hi) * 0.5
		var s := sin(mid)
		if atan2(s * EGG_TALL, cos(mid) * (1.0 - EGG_TAPER * s)) < want:
			lo = mid
		else:
			hi = mid
	var phi := (lo + hi) * 0.5
	var sp := sin(phi)
	var cp := cos(phi)
	# Radius from whichever of height or width is better conditioned here.
	var radius := q.y / (sp * EGG_TALL) if absf(sp) > 0.7 else h / (cp * (1.0 - EGG_TAPER * sp))
	var theta := atan2(q.x, q.z)
	return Vector3(cp * sin(theta), sp, cp * cos(theta)) * radius


# The tile shape for a cell: rounded on the sides that end its piece. `same`
# says, for each direction in TSBoard.DIRS order (east, north, west, south),
# whether the neighbour there is part of the same piece.
static func tile_key(same: Array) -> int:
	var key := 0
	for i in 4:
		if same[i]:
			key |= 1 << i
	return key


static func _key_sides(key: int) -> Array:
	var same: Array = []
	for i in 4:
		same.append(key & (1 << i) != 0)
	return same


# How far down the shell depth `d` is, for the darkening of deeper tiles:
# 0 at a fresh ball's surface, 1 at the bottom layer. A one-layer ball is all
# surface.
static func depth_shade(d: int, depth: int) -> float:
	if depth <= 1:
		return 0.0
	return clampf(float(depth - 1 - d) / float(depth - 1), 0.0, 1.0)


# A geode's first cell -- the left one lying across the ball, the lower one
# lying up it -- which its row of dots starts from. Its two cells can come in
# either order (a saved ball lists them cell by cell), and across the seam
# where the columns wrap the left one has the higher column.
func _geode_origin(id: int) -> Vector2i:
	var a: Vector2i = board.plate_cols[id][0]
	var b: Vector2i = board.plate_cols[id][1]
	if a.y == b.y:
		return a if board.wrap_col(a.x + 1) == b.x else b
	return a if a.y < b.y else b


# True when nothing sits on depth `d` of this cell's stack, so a raised mini
# square there has room and never pokes into the tile above.
static func _open_above(stack: Array, d: int) -> bool:
	for above in range(d + 1, stack.size()):
		if int(stack[above]) != TSBoard.HOLE:
			return false
	return true


func rebuild() -> void:
	if board.shell_depth != _caps_depth or cap_style != _caps_style:
		_build_caps()
	_build_tie_wires()
	var tallest := 1
	var sets := {}   # tile key -> [[colour, custom], ...]
	var studs: Array = []
	var spots: Array = []
	var pips: Array = []

	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			var stack: Array = board.cells[c][r]
			tallest = maxi(tallest, stack.size())
			for d in stack.size():
				var p: int = stack[d]
				if p == TSBoard.HOLE or hidden_plates.has(p):
					continue
				var kind: int = board.plate_kind[p]
				var key := tile_key(_same_sides(c, r, d, p))
				if not sets.has(key):
					sets[key] = []
				var shade := depth_shade(d, board.shell_depth)
				var colour: Color = ARMOR_COLOR if board.armored.has(p) else TYPE_COLORS[kind]
				var fogged := board.fog.has(Vector2i(c, r)) and _open_above(stack, d)
				if board.prisms.has(p):
					colour = (TYPE_COLORS[int(board.prisms[p])] as Color).lerp(Color.WHITE, PRISM_GLASS)
				if fogged:
					# Under fog: grey, nothing on it shown, a cloud of puffs above.
					sets[key].append([FOG_GREY, Color(c, r, d, shade)])
					for k in 3:   # big soft puffs, overlapping into one cloud
						var off: Vector2 = [Vector2(-0.2, 0.12), Vector2(0.2, 0.12), Vector2(0.0, -0.16)][k]
						studs.append([FOG_PUFF, Color(c + off.x, r + off.y, d + ARMOR_STUD_RISE * (2.0 + float(k)), shade)])
					continue
				if board.vined.has(p):
					colour = colour.lerp(VINE_GREEN, VINE_TINT)
				sets[key].append([colour, Color(c, r, d, shade)])
				var open := _open_above(stack, d)
				if board.vined.has(p) and open:
					# A stem zigzagging across the cell, and a leaf off it.
					var zig := 1.0 if (c + r) % 2 == 0 else -1.0
					for k in [-1.0, 0.0, 1.0]:
						pips.append([VINE_GREEN, Color(c + k * 0.26, r + k * 0.26 * zig, d + ARMOR_STUD_RISE, shade)])
					pips.append([VINE_LEAF, Color(c + 0.24, r - 0.24 * zig, d + ARMOR_STUD_RISE * 1.5, shade)])
				if board.prisms.has(p) and open:
					studs.append([TYPE_COLORS[int(board.prisms[p])], Color(c, r, d + ARMOR_STUD_RISE, shade)])
					pips.append([Color.WHITE, Color(c - 0.12, r - 0.12, d + ARMOR_STUD_RISE * 2.0, shade)])
				if board.charged.has(p) and open:
					studs.append([BLAST_BOMB, Color(c, r, d + ARMOR_STUD_RISE, shade)])
					pips.append([BLAST_SPARK, Color(c + 0.14, r + 0.14, d + ARMOR_STUD_RISE * 2.0, shade)])
				if board.boss_spots.has(p) and open:
					spots.append([BOSS_SPOT, Color(c, r, d + ARMOR_STUD_RISE, shade)])
					pips.append([BOSS_GLINT, Color(c - 0.1, r - 0.1, d + ARMOR_STUD_RISE * 2.0, shade)])
				if board.locked.has(p) and open:
					studs.append([LOCK_GOLD, Color(c, r, d + ARMOR_STUD_RISE, shade)])
					pips.append([LOCK_HOLE, Color(c, r, d + ARMOR_STUD_RISE * 2.0, shade)])
				if p == board.key_piece:
					if open:
						studs.append([KEY_GOLD, Color(c, r, d + ARMOR_STUD_RISE, shade)])
					else:   # buried: a glint on top of the stack shows where to dig
						var top := stack.size() - 1
						pips.append([KEY_GLINT, Color(c, r, top + ARMOR_STUD_RISE * 2.0, depth_shade(top, board.shell_depth))])
				if board.armored.has(p) and _open_above(stack, d):
					studs.append([TYPE_COLORS[TSBoard.BLOCKER], Color(c, r, d + ARMOR_STUD_RISE, shade)])
				if board.ties.has(p) and _open_above(stack, d):
					var layers := int(board.ties[p])
					for k in layers:
						var dx := (float(k) - float(layers - 1) * 0.5) * TIE_PIP_SPACING
						pips.append([TIE_PIP_COLOR, Color(c + dx, r, d + ARMOR_STUD_RISE, shade)])
				if board.geodes.has(p) and _open_above(stack, d) and _geode_origin(p) == Vector2i(c, r):
					# One row of crystal dots for the whole stone, along its length.
					var hits := int(board.geodes[p])
					var cols: Array = board.plate_cols[p]
					var across := (cols[0] as Vector2i).y == (cols[1] as Vector2i).y
					for k in hits:
						var along := 0.5 + (float(k) - float(hits - 1) * 0.5) * GEODE_PIP_SPACING
						var at := Vector2(c + along, r) if across else Vector2(c, r + along)
						pips.append([GEODE_PIP_COLOR, Color(at.x, at.y, d + ARMOR_STUD_RISE, shade)])

	for key in _tile_sets:
		if not sets.has(key):
			(_tile_sets[key] as MultiMeshInstance3D).multimesh.instance_count = 0
	for key in sets:
		if not _tile_sets.has(key):
			_tile_sets[key] = _bent_tiles(key, make_material(Color.WHITE, 1.0, 0.0, true, true))
		_fill_multi((_tile_sets[key] as MultiMeshInstance3D).multimesh, sets[key])
	if _studs == null:
		_studs = _bent_tiles(0, make_material(Color.WHITE, 1.0, 0.0, true, true), ARMOR_STUD_GAP)
	_fill_multi(_studs.multimesh, studs)
	if _spot_studs == null:
		var glow_mat := make_material(Color.WHITE, 1.0, 0.3, true, true)
		_spot_studs = _bent_tiles(0, glow_mat, ARMOR_STUD_GAP)
		# The weak spots breathe: a glow swelling and fading, so they read as "hit here".
		_spot_pulse = create_tween().set_loops()
		_spot_pulse.tween_method(func(v: float) -> void: glow_mat.set_shader_parameter("glow", v), 0.15, 0.75, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_spot_pulse.tween_method(func(v: float) -> void: glow_mat.set_shader_parameter("glow", v), 0.75, 0.15, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fill_multi(_spot_studs.multimesh, spots)
	if _pips == null:
		_pips = _bent_tiles(0, make_material(Color.WHITE, 1.0, 0.0, true, true), TIE_PIP_GAP)
	_fill_multi(_pips.multimesh, pips)
	_sync_bugs()
	_sync_twins()
	_sync_pigs()

	max_radius = CORE_RADIUS + float(tallest) * LAYER_H


# A MultiMesh of tiles of one shape, which the shader bends onto the shell:
# each instance carries its cell (column, row, depth) and depth shade in its
# custom data, and its colour. Instance transforms stay at the identity.
func _bent_tiles(key: int, material: Material, gap: float = RIM_GAP) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = TSToon.tile(_key_sides(key), gap)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	# The mesh is one unit box at the origin until the shader moves it, so
	# give culling the whole egg instead.
	mmi.custom_aabb = AABB(Vector3.ONE * -20.0, Vector3.ONE * 40.0)
	add_child(mmi)
	return mmi


func _fill_multi(mm: MultiMesh, tiles: Array) -> void:
	mm.instance_count = tiles.size()
	for i in tiles.size():
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_color(i, tiles[i][0])
		mm.set_instance_custom_data(i, tiles[i][1])


func _same_sides(c: int, r: int, d: int, p: int) -> Array:
	var out: Array = []
	for dir in TSBoard.DIRS:
		var dv: Vector2i = dir
		var rr := r + dv.y
		if not board.in_rows(rr):
			out.append(false)
			continue
		var side: Array = board.cells[board.wrap_col(c + dv.x)][rr]
		out.append(d < side.size() and int(side[d]) == p)
	return out


# A free-standing piece, used for the aiming footprint. `cols` are its columns
# and `depths` the depth each block will settle at. It is see-through and
# draws through the shell, so a piece slid in under an overhang stays visible.
func make_plate(kind: int, cols: Array, depths: Array, alpha: float, glow: float, tint := Color(0, 0, 0, 0)) -> Node3D:
	var root := Node3D.new()
	var mat := TSToon.material(tint if tint.a > 0.0 else TYPE_COLORS[kind], alpha, glow, true, false, true)   # `tint` in place of the kind's colour (a miss: grey)
	var sets := {}
	for i in cols.size():
		var v: Vector2i = cols[i]
		var same: Array = []
		for dir in TSBoard.DIRS:
			var dv: Vector2i = dir
			var j := cols.find(Vector2i(board.wrap_col(v.x + dv.x), v.y + dv.y))
			same.append(j >= 0 and depths[j] == depths[i])
		var key := tile_key(same)
		if not sets.has(key):
			sets[key] = []
		sets[key].append([Color.WHITE, Color(v.x, v.y, float(depths[i]), 0.0)])
	for key in sets:
		var mmi := _bent_tiles(key, mat)
		remove_child(mmi)
		root.add_child(mmi)
		_fill_multi(mmi.multimesh, sets[key])
	return root


func _tile(xform: Transform3D, material: Material, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xform
	mi.material_override = material
	return mi


# A block breaking: it swells and lights up where it stood, then cracks into
# shards in its own colour that tumble away from the ball, spin and shrink
# out (stone breaks into more, smaller chips). `step` delays a block by that
# many beats (everything from one drop is step 1), so a chain pops in waves.
# Each block reports the moment it cracks through tile_popped, for the 2D
# sparks, sound and shake that go with it (TSGame).
signal tile_popped(at: Vector3, outward: Vector3, kind: int, step: int, total: int, event: String)

const POP_SWELL := 0.09      # the swell before the crack
const POP_BEAT := 0.18       # between the waves of a chain
const BIG_CLEAR := 20        # a clear of more blocks than this breaks them into fewer shards

func spawn_clear_fx(fx: Array) -> void:
	var loose := TSToon.tile([false, false, false, false], RIM_GAP)
	for e in fx:
		var kind: int = e[3]
		var step: int = e[4]
		var event: String = e[5] if e.size() > 5 else ""   # "armor", "hit", "vine", "locked" or "unlock" (see TSBoard._destroy)
		var xf := cell_transform(e[0], e[1], float(e[2]))
		var colour: Color = ARMOR_COLOR if event == "armor" else TYPE_COLORS[kind]
		if event == "vine":
			colour = VINE_LEAF      # the vine flies off; the piece stays
		elif event == "unlock":
			colour = LOCK_GOLD      # the padlock flies off; a plain blocker stays
		elif event == "bug":
			_bug_flies(int(e[6]), 0.08 + POP_BEAT * float(maxi(step - 1, 0)))
		if event in ["locked", "bug", "twin_wake", "pig_hit", "prism", "fog", "blast", "boss"]:
			# A padlock or a prism shrugs the hit off, or a wisp of fog blows
			# away, or a blast piece goes off (what it breaks has its own
			# entries): nothing breaks here -- it only clinks, chimes, puffs or bangs.
			var at := _fx_root.to_global(xf.origin)
			var out := (at - global_position).normalized()
			var wait := create_tween()
			wait.tween_interval(0.08 + POP_BEAT * float(maxi(step - 1, 0)))
			wait.tween_callback(func(): tile_popped.emit(at, out, kind, step, fx.size(), event))
			continue

		var holder := Node3D.new()
		holder.position = xf.origin
		_fx_root.add_child(holder)
		var mat := make_material(colour, 1.0, 0.0)
		holder.add_child(_tile(Transform3D(xf.basis, Vector3.ZERO), mat, loose))

		var delay := 0.08 + POP_BEAT * float(maxi(step - 1, 0)) + _fx_rng.randf_range(0.0, 0.04)
		var tw := holder.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(holder, "scale", Vector3.ONE * 1.22, POP_SWELL).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mat, "shader_parameter/glow", 0.85, POP_SWELL)
		tw.tween_callback(func():
			if not is_instance_valid(holder):
				return
			_shatter(xf, colour, kind, loose, fx.size() > BIG_CLEAR)
			tile_popped.emit(holder.global_position, (holder.global_position - global_position).normalized(), kind, step, fx.size(), event)
			holder.queue_free())


## The shards of one block: quarters of it (sixths for stone), flung out from
## the ball and fanned apart, each spinning down to nothing.
func _shatter(xf: Transform3D, colour: Color, kind: int, mesh: Mesh, big: bool) -> void:
	var stone := kind == TSBoard.BLOCKER or kind == TSBoard.GEODE or kind == TSBoard.TWIN or kind == TSBoard.PIG
	var outward := xf.origin.normalized()
	var mat := make_material(colour, 1.0, 0.7)
	var n := 3 if big else (6 if stone else 4)   # fewer, on a big clear: they add up on a phone
	for i in n:
		var a := TAU * (float(i) + _fx_rng.randf_range(-0.2, 0.2)) / float(n)
		var off := Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.26)
		var shard := Node3D.new()
		_fx_root.add_child(shard)
		shard.position = xf.origin + xf.basis * off
		var s := _fx_rng.randf_range(0.34, 0.42) if stone else _fx_rng.randf_range(0.44, 0.52)
		shard.add_child(_tile(Transform3D(xf.basis * Basis.from_scale(Vector3(s, 0.85, s)), Vector3.ZERO), mat, mesh))
		var fan := (xf.basis * off).normalized()
		var to := shard.position + outward * _fx_rng.randf_range(1.8, 2.8) + fan * _fx_rng.randf_range(0.9, 1.6)
		var life := _fx_rng.randf_range(0.5, 0.7) * (1.2 if stone else 1.0)
		var spin := Vector3(_fx_rng.randf_range(-8.0, 8.0), _fx_rng.randf_range(-8.0, 8.0), _fx_rng.randf_range(-8.0, 8.0))
		var tw := shard.create_tween()
		tw.tween_property(shard, "position", to, life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(shard, "rotation", spin, life)
		tw.parallel().tween_property(shard, "scale", Vector3.ONE * 0.05, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(shard.queue_free)
	# The flash fades off the shards as they fly.
	var glow := create_tween()
	glow.tween_property(mat, "shader_parameter/glow", 0.0, 0.3)


# Floating score over the clear, as in the footage: handwritten, in pink on a
# thick paper-coloured outline.
func spawn_popup(text: String, fx: Array) -> void:
	if fx.is_empty():
		return
	var centre := Vector3.ZERO
	for e in fx:
		centre += cell_transform(e[0], e[1], float(e[2])).origin
	centre /= float(fx.size())
	var where := centre + centre.normalized() * 1.2

	var label := Label3D.new()
	label.text = text
	label.font = TSToon.hand_font()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96
	label.pixel_size = 0.012
	label.outline_size = 28
	label.modulate = Color(1.0, 0.45, 0.60)
	label.outline_modulate = TSToon.PAPER
	label.position = where
	_fx_root.add_child(label)

	var tw := label.create_tween()
	tw.tween_property(label, "position", where + where.normalized() * 2.0, 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.5)
	tw.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.6).set_delay(0.5)
	tw.tween_callback(label.queue_free)


## The vines spreading onto piece `id`: a burst of leaves off each of its cells
## (the rebuild then shows it wrapped).
func spawn_vine_growth(id: int) -> void:
	if not board.plate_cols.has(id):
		return
	var loose := TSToon.tile([false, false, false, false], RIM_GAP)
	var d := board.depth_of(id)
	for col in board.plate_cols[id]:
		var v: Vector2i = col
		_shatter(cell_transform(v.x, v.y, float(d)), VINE_LEAF, TSBoard.TIE, loose, true)


# -- ladybugs (TSBoard.bugs) --------------------------------------------------------

## Every ladybug where the board has it: new ones appear on their piece, and one
## whose piece has changed (or fallen) crawls over to where it is now.
func _sync_bugs() -> void:
	for n in _bugs.keys():
		if not board.bugs.has(n):
			(_bugs[n] as Node3D).queue_free()
			_bugs.erase(n)
	for n in board.bugs:
		var to := _bug_seat(int(board.bugs[n]))
		if not _bugs.has(n):
			var bug := _make_bug()
			bug.transform = to
			bug.set_meta("to", to)
			_bugs[n] = bug
			continue
		var node: Node3D = _bugs[n]
		var was: Transform3D = node.get_meta("to")
		if was.origin.distance_to(to.origin) < 0.01:
			continue
		# Head first: turned the way it goes, flat on the shell.
		var up := to.basis.y
		var ahead := to.origin - node.position
		ahead = (ahead - up * ahead.dot(up)).normalized()
		if ahead.length() > 0.5:
			to.basis = Basis(up.cross(-ahead), up, -ahead)
		node.set_meta("to", to)
		var from := node.transform
		if node.has_meta("walk") and (node.get_meta("walk") as Tween).is_valid():
			(node.get_meta("walk") as Tween).kill()
		var walk := node.create_tween()
		node.set_meta("walk", walk)
		walk.tween_interval(BUG_WAIT)
		walk.tween_method(func(t: float) -> void:
			# Round the shell, not through it, waddling as it goes.
			var out := lerpf(from.origin.length(), to.origin.length(), t) + sin(t * PI) * 0.12
			var turn := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), minf(t * 2.5, 1.0))
			node.position = from.origin.lerp(to.origin, t).normalized() * out
			node.basis = Basis(turn) * Basis(Vector3.UP, sin(t * TAU * 3.0) * 0.22), 0.0, 1.0, BUG_CRAWL)
		walk.tween_callback(func() -> void: node.transform = to)


## Where a ladybug sits on piece `id`: on top of its middle block, or the first
## one showing.
func _bug_seat(id: int) -> Transform3D:
	var cols: Array = board.plate_cols[id]
	var d := board.depth_of(id)
	var at: Vector2i = cols[cols.size() / 2]
	for col in [at] + cols:
		var v: Vector2i = col
		if _open_above(board.cells[v.x][v.y], d):
			at = v
			break
	var xf := cell_transform(at.x, at.y, float(d))
	var up := xf.basis.y.normalized()
	var right := (xf.basis.x - up * xf.basis.x.dot(up)).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), xf.origin + up * LAYER_H * 0.5)


## A ladybug, head toward -z, about a cell long: a red shell with a seam and
## spots, a black head, two bright eyes and feelers.
func _make_bug() -> Node3D:
	var bug := Node3D.new()
	add_child(bug)
	var red := make_material(BUG_RED, 1.0)
	var black := make_material(BUG_BLACK, 1.0, 0.0, false)
	var white := make_material(Color.WHITE, 1.0, 0.2, false)
	var part := func(at: Vector3, size: Vector3, mat: Material) -> void:
		_blob(Transform3D(Basis.IDENTITY, at), size, mat, bug)
	part.call(Vector3(0.0, 0.1, -0.42), Vector3(0.56, 0.42, 0.44), black)
	part.call(Vector3(0.0, 0.12, 0.08), Vector3(0.96, 0.7, 1.02), red)
	part.call(Vector3(0.0, 0.14, 0.08), Vector3(0.07, 0.7, 1.02), black)   # the seam
	for s: float in [-1.0, 1.0]:
		part.call(Vector3(0.24 * s, 0.35, -0.12), Vector3(0.22, 0.16, 0.22), black)
		part.call(Vector3(0.29 * s, 0.32, 0.22), Vector3(0.24, 0.16, 0.24), black)
		part.call(Vector3(0.17 * s, 0.26, -0.54), Vector3(0.19, 0.19, 0.17), white)
		part.call(Vector3(0.17 * s, 0.3, -0.61), Vector3(0.09, 0.1, 0.08), black)
		part.call(Vector3(0.2 * s, 0.3, -0.74), Vector3(0.08, 0.08, 0.24), black)
		for k in 3:   # feet
			part.call(Vector3(0.48 * s, 0.0, -0.18 + 0.27 * k), Vector3(0.22, 0.1, 0.1), black)
	return bug


## Ladybug `n` shooed off: it hops, and buzzes away from the egg.
func _bug_flies(n: int, delay: float) -> void:
	if not _bugs.has(n):
		return
	var node: Node3D = _bugs[n]
	_bugs.erase(n)
	if node.has_meta("walk") and (node.get_meta("walk") as Tween).is_valid():
		(node.get_meta("walk") as Tween).kill()
	var from := node.position
	var out := from.normalized()
	var side := out.cross(Vector3.UP).normalized()
	var base := node.basis
	var tw := node.create_tween()
	tw.tween_interval(delay)
	tw.tween_method(func(t: float) -> void:
		node.position = from + out * t * 3.2 + Vector3.UP * t * t * 5.0 + side * sin(t * TAU * 1.5) * 0.7 * t
		node.basis = (base * Basis(Vector3.UP, sin(t * TAU * 5.0) * 0.35)).scaled(Vector3.ONE * (1.0 + 0.25 * sin(minf(t * 4.0, 1.0) * PI) - 0.85 * t * t)), 0.0, 1.0, 0.9)
	tw.tween_callback(node.queue_free)


# -- the Sleepy Twins (TSBoard.twins) -------------------------------------------------

## A face on each twin showing: asleep and breathing slowly, or wide awake and
## hopping, with its dots. Made anew when that changes; hidden while something
## lies on top of it.
func _sync_twins() -> void:
	for id in _twins.keys():
		if not board.twins.has(id) or int((_twins[id] as Node3D).get_meta("awake")) != int(board.twins[id]):
			(_twins[id] as Node3D).queue_free()
			_twins.erase(id)
	for id in board.twins:
		if not _twins.has(id):
			_twins[id] = _make_twin(int(board.twins[id]))
		var node: Node3D = _twins[id]
		node.transform = _twin_seat(id)
		var d := board.depth_of(id)
		node.visible = not hidden_plates.has(id) and (board.plate_cols[id] as Array).any(func(v: Vector2i) -> bool: return _open_above(board.cells[v.x][v.y], d))


## On top of a twin's four cells, in the middle, and as big as they are.
func _twin_seat(id: int) -> Transform3D:
	var at := Vector3.ZERO
	var up := Vector3.ZERO
	var right := Vector3.ZERO
	var d := board.depth_of(id)
	for v: Vector2i in board.plate_cols[id]:
		var xf := cell_transform(v.x, v.y, float(d))
		up += xf.basis.y.normalized()
		right += xf.basis.x.normalized()
		at += (xf.origin + xf.basis.y.normalized() * LAYER_H * 0.5) * 0.25
	up = up.normalized()
	right = (right - up * right.dot(up)).normalized()
	return Transform3D(Basis(right, up, right.cross(up)).scaled(Vector3.ONE * TWIN_FACE), at)


## A twin's face, top toward -z, for one cell: `awake` drops left, 0 asleep.
func _make_twin(awake: int) -> Node3D:
	var root := Node3D.new()
	root.set_meta("awake", awake)
	add_child(root)
	var face := Node3D.new()
	root.add_child(face)
	var ink := make_material(TWIN_INK, 1.0, 0.0, false)
	var white := make_material(Color.WHITE, 1.0, 0.2, false)
	var pink := make_material(Color(1.0, 0.62, 0.68), 1.0, 0.0, false)
	var cap := make_material(TWIN_CAP, 1.0)
	var part := func(at: Vector3, size: Vector3, mat: Material, turn := 0.0) -> void:
		_blob(Transform3D(Basis(Vector3.UP, turn), at), size, mat, face)
	# The nightcap: a white brim, the cap leaning over, its pom-pom.
	part.call(Vector3(-0.02, 0.08, -0.4), Vector3(0.6, 0.3, 0.36), cap)
	part.call(Vector3(0.22, 0.12, -0.47), Vector3(0.44, 0.24, 0.22), cap, -0.35)
	part.call(Vector3(0.45, 0.14, -0.38), Vector3(0.17, 0.2, 0.17), white)
	part.call(Vector3(-0.02, 0.12, -0.27), Vector3(0.72, 0.24, 0.13), white)
	for s: float in [-1.0, 1.0]:
		part.call(Vector3(0.36 * s, 0.03, 0.12), Vector3(0.16, 0.06, 0.12), pink)
		if awake > 0:
			part.call(Vector3(0.19 * s, 0.05, -0.06), Vector3(0.28, 0.12, 0.3), ink)
			part.call(Vector3(0.19 * s, 0.09, -0.06), Vector3(0.22, 0.12, 0.24), white)
			part.call(Vector3(0.18 * s, 0.14, -0.05), Vector3(0.11, 0.08, 0.13), ink)
		else:   # a lid shut in a curve
			for k in 7:
				var a := lerpf(-1.1, 1.1, k / 6.0)
				part.call(Vector3(0.2 * s + 0.11 * sin(a), 0.04, -0.1 + 0.11 * cos(a)), Vector3(0.06, 0.08, 0.06), ink)
	part.call(Vector3(0.0, 0.04, 0.17), Vector3(0.16, 0.08, 0.15) if awake > 0 else Vector3(0.09, 0.06, 0.07), ink)
	for k in awake:
		part.call(Vector3((float(k) - float(awake - 1) * 0.5) * 0.24, 0.06, 0.36), Vector3(0.19, 0.12, 0.17), ink)
		part.call(Vector3((float(k) - float(awake - 1) * 0.5) * 0.24, 0.1, 0.36), Vector3(0.14, 0.12, 0.13), make_material(TWIN_GOLD, 1.0, 0.3, false))
	var tw := face.create_tween().set_loops()
	var big := Vector3.ONE * (1.1 if awake > 0 else 1.05)
	var beat := 0.22 if awake > 0 else 1.1
	tw.tween_property(face, "scale", big, beat).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(face, "scale", Vector3.ONE, beat).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return root


# -- the Piggy Bank (TSBoard.pigs) ----------------------------------------------------

func _sync_pigs() -> void:
	for id in _pigs.keys():
		if not board.pigs.has(id):
			(_pigs[id] as Node3D).queue_free()
			_pigs.erase(id)
	for id in board.pigs:
		var hits := int(board.pigs[id])
		if _pigs.has(id) and int((_pigs[id] as Node3D).get_meta("hits")) != hits:
			(_pigs[id] as Node3D).queue_free()
			_pigs.erase(id)
		if not _pigs.has(id):
			_pigs[id] = _make_pig(hits)
		var node: Node3D = _pigs[id]
		node.transform = _twin_seat(id)
		var d := board.depth_of(id)
		node.visible = not hidden_plates.has(id) and (board.plate_cols[id] as Array).any(func(v: Vector2i) -> bool: return _open_above(board.cells[v.x][v.y], d))
		var badge: Label3D = node.get_meta("badge")
		badge.text = str(board.pig_clock)
		badge.modulate = Color(0.9, 0.2, 0.25) if board.pig_clock <= 3 else TWIN_INK
		badge.outline_modulate = badge.modulate   # bolder


## A pig's head, top toward -z, for one cell, with a crack for each hit taken.
func _make_pig(hits: int) -> Node3D:
	var root := Node3D.new()
	root.set_meta("hits", hits)
	add_child(root)
	var head := Node3D.new()
	root.add_child(head)
	var pink := make_material(PIG_PINK, 1.0)
	var dark := make_material(PIG_DARK, 1.0, 0.0, false)
	var ink := make_material(TWIN_INK, 1.0, 0.0, false)
	var white := make_material(Color.WHITE, 1.0, 0.2, false)
	var gold := make_material(TWIN_GOLD, 1.0, 0.3, false)
	var part := func(at: Vector3, size: Vector3, mat: Material, turn := 0.0) -> void:
		_blob(Transform3D(Basis(Vector3.UP, turn), at), size, mat, head)
	for s: float in [-1.0, 1.0]:
		part.call(Vector3(0.31 * s, 0.08, -0.3), Vector3(0.3, 0.2, 0.34), pink, -0.6 * s)
		part.call(Vector3(0.31 * s, 0.15, -0.29), Vector3(0.16, 0.12, 0.2), dark, -0.6 * s)
	part.call(Vector3(0.0, 0.05, 0.05), Vector3(0.9, 0.4, 0.8), pink)
	part.call(Vector3(0.0, 0.24, 0.16), Vector3(0.4, 0.2, 0.28), dark)   # the snout
	for s: float in [-1.0, 1.0]:
		part.call(Vector3(0.08 * s, 0.33, 0.16), Vector3(0.07, 0.06, 0.11), ink)
		part.call(Vector3(0.23 * s, 0.22, -0.05), Vector3(0.13, 0.1, 0.16), ink)
		part.call(Vector3(0.21 * s, 0.27, -0.08), Vector3(0.05, 0.04, 0.06), white)
	# A coin half in the slot on top of its head.
	part.call(Vector3(0.0, 0.2, -0.22), Vector3(0.3, 0.1, 0.07), ink)
	part.call(Vector3(0.0, 0.22, -0.29), Vector3(0.2, 0.08, 0.18), gold)
	for k in TSBoard.PIG_COINS.size() - hits:   # cracks zigzagging
		var side := 1.0 if k == 0 else -1.0
		for j in 5:   # down the side of its face
			var turn := 0.95 if j % 2 == 0 else -0.95
			part.call(Vector3(side * 0.335, 0.2, -0.17 + 0.1 * j), Vector3(0.17, 0.08, 0.05), ink, turn)
	# The badge: drops before it leaves.
	part.call(Vector3(0.38, 0.12, 0.38), Vector3(0.42, 0.2, 0.42), ink)
	part.call(Vector3(0.38, 0.17, 0.38), Vector3(0.36, 0.2, 0.36), white)
	var badge := Label3D.new()
	badge.font = TSToon.hand_font()
	badge.font_size = 72
	badge.pixel_size = 0.0042
	badge.outline_size = 8
	badge.position = Vector3(0.38, 0.3, 0.38)
	badge.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	head.add_child(badge)
	root.set_meta("badge", badge)
	var tw := head.create_tween().set_loops()
	tw.tween_property(head, "scale", Vector3.ONE * 1.05, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(head, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return root


## The pig leaving with its coins: it hops off the egg and bounces away. Call it
## before the rebuild that would clear it.
func pig_trots_off(id: int) -> void:
	if not _pigs.has(id):
		return
	var node: Node3D = _pigs[id]
	_pigs.erase(id)
	(node.get_meta("badge") as Label3D).visible = false
	var from := node.position
	var out := from.normalized()
	var side := out.cross(Vector3.UP).normalized()
	var base := node.basis
	var tw := node.create_tween()
	tw.tween_method(func(t: float) -> void:
		node.position = from + out * minf(t * 5.0, 1.0) * 1.6 + side * t * 9.0 + Vector3.UP * absf(sin(t * PI * 4.0)) * 1.1
		node.basis = base * Basis(Vector3.UP, sin(t * TAU * 2.0) * 0.25), 0.0, 1.0, 1.4)
	tw.tween_callback(node.queue_free)


# -- the Shell Keeper's face (TSBoard.boss_max) -----------------------------------
#
# On a boss level the egg is the boss: a wolf. Its eyes -- yellow, slit,
# under scowling brows -- and pointed ears sit on the top cap, and two paws
# grip the bottom cap with their claws. All of it hangs on `boss_face`, which
# the game turns about the egg's axis to face the camera (front is +Z), so the
# wolf always glares at the player whichever way the egg is turned.

const WOLF_FUR := Color(0.44, 0.46, 0.58)
const WOLF_DARK := Color(0.2, 0.2, 0.28)
const WOLF_EAR := Color(0.96, 0.66, 0.7)
const WOLF_EYE := Color(1.0, 0.84, 0.25)
const WOLF_EYE_ANGRY := Color(1.0, 0.3, 0.26)
const WOLF_CLAW := Color(0.97, 0.94, 0.86)
const JAW_OPEN_UP := 1.7     # how far the top of a beaten Keeper lifts
const JAW_OPEN_DOWN := 1.4   # and its bottom drops


func _build_boss_face(cap_r: float) -> void:
	if _charge_tween != null and _charge_tween.is_valid():
		_charge_tween.kill()
	_charge_level = -1   # a new face: its power loop starts afresh
	boss_face = Node3D.new()
	add_child(boss_face)
	_boss_eyes.clear()
	_eye_parts.clear()
	_x_eyes.clear()
	# Two jaws: everything up top (eyes, brows, ears, top teeth) and below
	# (paws, bottom teeth), which swing apart when the Keeper is beaten.
	_upper_jaw = Node3D.new()
	boss_face.add_child(_upper_jaw)
	_lower_jaw = Node3D.new()
	boss_face.add_child(_lower_jaw)
	var fur := make_material(WOLF_FUR, 1.0)
	var dark := make_material(WOLF_DARK, 1.0, 0.0, false)
	var ear_in := make_material(WOLF_EAR, 1.0, 0.0, false)
	var claw := make_material(WOLF_CLAW, 1.0)
	for side in [-1.0, 1.0]:
		var s: float = side
		# An eye peeking over the top: a slanted almond of glowing yellow
		# standing up to face the player, a slit pupil, a scowling brow.
		var eye := _facing(0.32 * s, 1.12, cap_r, 0.32, -0.25)
		var eye_mat := make_material(WOLF_EYE, 1.0, 0.6)
		_boss_eyes.append(eye_mat)
		_eye_parts.append(_blob(Transform3D(eye.basis.rotated(eye.basis.z, -0.3 * s), eye.origin), Vector3(1.25, 0.66, 0.26), eye_mat, _upper_jaw))
		_eye_parts.append(_blob(Transform3D(eye.basis, eye.origin + eye.basis.z * 0.1), Vector3(0.17, 0.56, 0.12), dark, _upper_jaw))
		# Knocked out: an X in place of the eye (hidden till then).
		for turn in [0.8, -0.8]:
			var x := _blob(Transform3D(eye.basis.rotated(eye.basis.z, turn), eye.origin + eye.basis.z * 0.12), Vector3(1.0, 0.2, 0.16), dark, _upper_jaw)
			x.visible = false
			_x_eyes.append(x)
		_eye_parts.append(_blob(Transform3D(eye.basis.rotated(eye.basis.z, 0.4 * s), eye.origin + eye.basis.y * 0.46 + eye.basis.x * 0.08 * s + eye.basis.z * 0.08), Vector3(1.2, 0.18, 0.16), dark, _upper_jaw))
		# An ear: a fur cone standing up off the dome, pink inside.
		var ear := _facing(0.55 * s, 1.34, cap_r, 0.0, 0.0)
		var up := (Vector3.UP + ear.basis.z * 0.35 + ear.basis.x * 0.25 * s).normalized()
		var ear_basis := Basis(up.cross(ear.basis.z).normalized(), up, ear.basis.z)
		_cone(Transform3D(ear_basis, ear.origin + up * 0.55), 0.55, 1.3, fur, _upper_jaw)
		_cone(Transform3D(ear_basis, ear.origin + up * 0.5 + ear.basis.z * 0.2), 0.3, 0.85, ear_in, _upper_jaw)
		# A paw gripping the bottom: a pad facing the player, three claws
		# hooked up over the shell.
		var paw := _facing(0.4 * s, -1.06, cap_r, 0.35, 0.25)
		_blob(paw, Vector3(1.3, 0.7, 0.5), fur, _lower_jaw)
		for k in 3:
			var off := float(k - 1)
			var dir := (paw.basis.y * 0.85 + paw.basis.z * 0.5 + paw.basis.x * off * 0.15).normalized()
			var b := Basis(dir.cross(paw.basis.z).normalized(), dir, paw.basis.z)
			_cone(Transform3D(b, paw.origin + paw.basis.x * off * 0.38 + paw.basis.y * 0.28 + dir * 0.36), 0.14, 0.72, claw, _lower_jaw)
	# Its jaws: teeth hanging from the top cap's rim over the shell, two big
	# fangs among them, and a row pointing up from the bottom rim -- the shell
	# caught between them.
	var tooth := make_material(WOLF_CLAW, 1.0)
	for k in 7:
		var th := (float(k) - 3.0) * 0.13
		var fang := k == 2 or k == 4
		var top := _facing(th, 1.03, cap_r, 0.26, 0.0)
		var down := Basis(-top.basis.x, -top.basis.y, top.basis.z)
		var h := 0.75 if fang else 0.42
		_cone(Transform3D(down, top.origin + down.y * h * 0.5), 0.17 if fang else 0.12, h, tooth, _upper_jaw)
	for k in 6:
		var th := (float(k) - 2.5) * 0.13
		var low := _facing(th, -1.03, cap_r, 0.26, 0.0)
		var h := 0.55 if k == 1 or k == 4 else 0.38
		_cone(Transform3D(low.basis, low.origin + low.basis.y * h * 0.5), 0.12, h, tooth, _lower_jaw)
	set_boss_angry(board.boss_raging())


## A frame at the shell's (theta, phi) -- theta from the face's front --
## `lift` out from it, standing upright to face out (z) the way the face
## looks, leaning back by `lean` (radians; negative leans with the dome).
func _facing(theta: float, phi: float, cap_r: float, lift: float, lean: float) -> Transform3D:
	var p := egg(_sphere_dir(theta, phi) * cap_r)
	var b := Basis(Vector3.UP, theta) * Basis(Vector3.RIGHT, lean)
	var out := Vector3(p.x, 0.0, p.z).normalized()
	return Transform3D(b, p + out * lift + Vector3.UP * lift * 0.3 * signf(phi))


## The Keeper's wolf face (the boss bar's), `k` times its bar size, centred at
## `at`: "calm", "angry" (red eyes, a frown), "ko" (X eyes, tongue out, ears
## down) or "smug" (laughing: eyes shut in arcs, a big grin with fangs).
static func draw_keeper_face(ci: CanvasItem, at: Vector2, k: float, mood: String, tilt := 0.0) -> void:
	ci.draw_set_transform(at, tilt, Vector2.ONE * k)
	var f := Vector2.ZERO
	var droop := 8.0 if mood == "ko" else 0.0
	for side in [-1.0, 1.0]:
		var ear := PackedVector2Array([f + Vector2(side * 6.0, -14.0), f + Vector2(side * (20.0 + droop * 0.6), -30.0 + droop * 1.6), f + Vector2(side * 21.0, -6.0)])
		ci.draw_colored_polygon(ear, TSBoardView.WOLF_FUR)
		ear.append(ear[0])
		ci.draw_polyline(ear, TSToon.INK, 3.0 / sqrt(k), true)
		ci.draw_colored_polygon(PackedVector2Array([f + Vector2(side * 10.0, -14.0), f + Vector2(side * (18.0 + droop * 0.4), -24.0 + droop * 1.2), f + Vector2(side * 18.0, -11.0)]), TSBoardView.WOLF_EAR)
	ci.draw_circle(f, 21.0, TSToon.INK, true, -1.0, true)
	ci.draw_circle(f, 21.0 - 3.0 / sqrt(k), TSBoardView.WOLF_FUR, true, -1.0, true)
	ci.draw_circle(f + Vector2(0.0, 9.0), 9.0, Color(0.86, 0.86, 0.92), true, -1.0, true)   # the muzzle
	var lw := 3.0 / sqrt(k)
	match mood:
		"ko":
			for side in [-1.0, 1.0]:   # X eyes
				var eye := f + Vector2(side * 8.0, -5.0)
				ci.draw_line(eye + Vector2(-3.5, -3.5), eye + Vector2(3.5, 3.5), TSToon.INK, lw, true)
				ci.draw_line(eye + Vector2(-3.5, 3.5), eye + Vector2(3.5, -3.5), TSToon.INK, lw, true)
			ci.draw_circle(f + Vector2(3.0, 17.5), 4.0, Color(1.0, 0.5, 0.58), true, -1.0, true)   # the tongue lolling out
			ci.draw_arc(f + Vector2(0.0, 14.0), 6.0, 0.2, PI - 0.2, 10, TSToon.INK, lw, true)
		"smug":
			for side in [-1.0, 1.0]:   # eyes shut tight with laughing
				ci.draw_arc(f + Vector2(side * 8.0, -3.0), 4.5, PI + 0.3, TAU - 0.3, 10, TSToon.INK, lw, true)
			var grin := PackedVector2Array()
			for j in 9:
				var a := 0.15 + float(j) / 8.0 * (PI - 0.3)
				grin.append(f + Vector2(cos(a) * 11.0, 10.0 + sin(a) * 9.0))
			ci.draw_colored_polygon(grin, Color(0.45, 0.16, 0.22))
			grin.append(grin[0])
			ci.draw_polyline(grin, TSToon.INK, lw, true)
			for side in [-1.0, 1.0]:   # its fangs in the grin
				ci.draw_colored_polygon(PackedVector2Array([f + Vector2(side * 4.0, 11.0), f + Vector2(side * 9.0, 11.0), f + Vector2(side * 6.5, 16.0)]), Color.WHITE)
		_:
			var angry := mood == "angry"
			for side in [-1.0, 1.0]:
				var eye := f + Vector2(side * 8.0, -5.0)
				ci.draw_circle(eye, 5.0, TSToon.INK, true, -1.0, true)
				ci.draw_circle(eye, 3.6, TSBoardView.WOLF_EYE_ANGRY if angry else TSBoardView.WOLF_EYE, true, -1.0, true)
				ci.draw_line(eye + Vector2(side * 7.0, -8.0 if angry else -7.0), eye + Vector2(-side * 5.0, -5.0 if angry else -8.0), TSToon.INK, lw, true)
			for side in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([f + Vector2(side * 2.5, 14.0), f + Vector2(side * 8.5, 14.0), f + Vector2(side * 5.5, 22.0)]), Color.WHITE)
	ci.draw_circle(f + Vector2(0.0, 5.0), 3.5, TSToon.INK, true, -1.0, true)   # the nose
	ci.draw_set_transform(Vector2.ZERO)


## A weak spot hit: the Keeper winces -- its eyes flash white and squeeze
## shut, its top jolts up and the whole face shudders -- then glares again.
var _hurt_tween: Tween
var _eye_scales: Array = []
func boss_hurt() -> void:
	if boss_face == null or board.boss_hp <= 0:
		return
	if _eye_scales.size() != _eye_parts.size():
		_eye_scales.clear()
		for p: Node3D in _eye_parts:
			_eye_scales.append(p.scale)
	if _hurt_tween != null and _hurt_tween.is_valid():
		_hurt_tween.kill()
	for m in _boss_eyes:
		(m as ShaderMaterial).set_shader_parameter("albedo", Color.WHITE)
	for k in _eye_parts.size():
		var sc: Vector3 = _eye_scales[k]
		(_eye_parts[k] as Node3D).scale = Vector3(sc.x * 1.1, sc.y * 0.22, sc.z)
	_hurt_tween = boss_face.create_tween()
	_hurt_tween.tween_property(_upper_jaw, "position", Vector3.UP * 0.4, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(boss_face, "scale", Vector3(1.08, 0.93, 1.08), 0.06)
	_hurt_tween.parallel().tween_property(boss_face, "rotation:z", 0.09, 0.06)
	_hurt_tween.tween_property(boss_face, "rotation:z", -0.07, 0.08)
	_hurt_tween.tween_property(_upper_jaw, "position", Vector3.ZERO, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(boss_face, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(boss_face, "rotation:z", 0.0, 0.2)
	_hurt_tween.tween_interval(0.12)
	_hurt_tween.tween_callback(func() -> void:
		for k in _eye_parts.size():
			(_eye_parts[k] as Node3D).scale = _eye_scales[k]
		set_boss_angry(board.boss_raging()))


## A weak spot hit, at `at` (global) on the shell facing `outward`: a coral
## flash swells off it and fades, with a white core.
func spot_hit(at: Vector3, outward: Vector3) -> void:
	for layer in 2:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(BOSS_SPOT, 0.8) if layer == 0 else Color(1.0, 0.97, 0.9, 0.95)
		mat.no_depth_test = layer == 1
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = at + outward * 0.3
		mi.scale = Vector3.ONE * 0.2
		var big := 1.5 if layer == 0 else 0.6
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "scale", Vector3.ONE * big, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.3).set_delay(0.06)
		tw.chain().tween_callback(mi.queue_free)


## The Keeper beaten: knocked out, its eyes turn to X's and it jolts.
func knock_out() -> void:
	if boss_face == null:
		return
	set_boss_charge(0)
	if _hurt_tween != null and _hurt_tween.is_valid():
		_hurt_tween.kill()   # no wince finishing over the knockout
		for k in mini(_eye_parts.size(), _eye_scales.size()):
			(_eye_parts[k] as Node3D).scale = _eye_scales[k]
		boss_face.rotation.z = 0.0
		_upper_jaw.position = Vector3.ZERO
	for p: Node3D in _eye_parts:
		p.visible = false
	for x: Node3D in _x_eyes:
		x.visible = true
	var tw := boss_face.create_tween()
	tw.tween_property(boss_face, "scale", Vector3.ONE * 1.06, 0.07)
	tw.tween_property(boss_face, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The Keeper beaten (its health at 0): its eyes go dark and its jaws swing
## open over `seconds` -- the top of the shell with its eyes, ears and teeth
## lifting, the bottom with its paws and teeth dropping.
func open_jaws(seconds := 0.6) -> void:
	if boss_face == null:
		return
	for m in _boss_eyes:
		(m as ShaderMaterial).set_shader_parameter("albedo", WOLF_DARK)
		(m as ShaderMaterial).set_shader_parameter("glow", 0.0)
	var tw := boss_face.create_tween().set_parallel()
	for part: Node3D in [_upper_jaw, _lower_jaw] + _caps:
		var top := part == _upper_jaw or (part != _lower_jaw and _cap_height(part) > 0.0)
		tw.tween_property(part, "position", part.position + Vector3.UP * (JAW_OPEN_UP if top else -JAW_OPEN_DOWN), seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Gone in a poof: the beaten Keeper -- its caps and face -- shrinks away to
## nothing in `seconds` (the game puffs a cloud over it). The next egg's
## caps are built afresh (reset_caps).
func poof_egg(seconds := 0.18, delay := 0.0) -> void:
	var parts: Array = _caps.duplicate()
	if boss_face != null:
		parts.append(boss_face)
	for part: Node3D in parts:
		var tw := part.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(part, "scale", Vector3.ONE * 0.01, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(part.hide)


## Builds the caps (and a boss's face) afresh at the next rebuild -- after a
## beaten Keeper's opened jaws and poof.
func reset_caps() -> void:
	_caps_depth = -1
	for id in _twins:   # the last egg's twins
		(_twins[id] as Node3D).queue_free()
	_twins.clear()
	for id in _pigs:
		(_pigs[id] as Node3D).queue_free()
	_pigs.clear()
	for n in _bugs:   # the last egg's ladybugs
		(_bugs[n] as Node3D).queue_free()
	_bugs.clear()


## Where a cap part sits up or down the egg: above the middle for the top cap.
func _cap_height(part: Node3D) -> float:
	if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
		return part.position.y + (part as MeshInstance3D).get_aabb().get_center().y
	return part.position.y


## The wolf's eyes: yellow, or red once the Keeper is angry.
func set_boss_angry(angry: bool) -> void:
	for m in _boss_eyes:
		(m as ShaderMaterial).set_shader_parameter("albedo", WOLF_EYE_ANGRY if angry else WOLF_EYE)


## Its power coming, shown on the face by how many drops are left till its
## turn (`due`; 0 stops it), each step a different loop:
##   3+  watching: a slow, heavy breath -- the face rising and sinking, its
##       eyes' glow swelling with it;
##   2   growling: a low shiver every second or so, and the eyes pulsing
##       brighter, faster;
##   1   about to strike: eyes blazing red and throbbing, and the whole face
##       trembling without a stop.
## It moves only the face's position and its eyes' glow, so a wince or the
## roar (scale, tilt, jaws) plays over it.
var _charge_tween: Tween
var _charge_level := -1
func set_boss_charge(due: int) -> void:
	var level := 0 if due <= 0 or boss_face == null or board.boss_hp <= 0 else clampi(due, 1, 3)
	if level == _charge_level:
		return
	_charge_level = level
	if _charge_tween != null and _charge_tween.is_valid():
		_charge_tween.kill()
	if boss_face == null:
		return
	boss_face.position = Vector3.ZERO
	var glow := func(v: float) -> void:
		for m in _boss_eyes:
			(m as ShaderMaterial).set_shader_parameter("glow", v)
	glow.call(0.6)
	if level == 0:
		return
	_charge_tween = boss_face.create_tween().set_loops()
	match level:
		3:
			_charge_tween.tween_property(boss_face, "position:y", 0.12, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_charge_tween.parallel().tween_method(glow, 0.5, 0.9, 1.3).set_trans(Tween.TRANS_SINE)
			_charge_tween.tween_property(boss_face, "position:y", 0.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_charge_tween.parallel().tween_method(glow, 0.9, 0.5, 1.3).set_trans(Tween.TRANS_SINE)
		2:
			_charge_tween.tween_method(glow, 0.6, 1.4, 0.35).set_trans(Tween.TRANS_SINE)
			for k in 6:
				_charge_tween.tween_property(boss_face, "position:x", 0.05 if k % 2 == 0 else -0.05, 0.045)
			_charge_tween.tween_property(boss_face, "position:x", 0.0, 0.045)
			_charge_tween.tween_method(glow, 1.4, 0.6, 0.35).set_trans(Tween.TRANS_SINE)
			_charge_tween.tween_interval(0.5)
		1:
			_charge_tween.tween_callback(func() -> void: set_boss_angry(true))
			for k in 8:
				_charge_tween.tween_property(boss_face, "position", Vector3(0.045 if k % 2 == 0 else -0.045, 0.03 if k % 4 < 2 else 0.0, 0.0), 0.035)
				_charge_tween.parallel().tween_method(glow, 2.2 if k % 4 < 2 else 1.0, 1.0 if k % 4 < 2 else 2.2, 0.035)


## The Keeper winds up for its turn: eyes flash red, it rears back and its
## jaws gape wide, it shakes with a roar, then settles. About ROAR_SECONDS.
const ROAR_SECONDS := 0.55
func boss_roar() -> void:
	if boss_face == null or board.boss_hp <= 0:
		return
	if _hurt_tween != null and _hurt_tween.is_valid():
		_hurt_tween.kill()
		for k in mini(_eye_parts.size(), _eye_scales.size()):
			(_eye_parts[k] as Node3D).scale = _eye_scales[k]
	set_boss_angry(true)
	_hurt_tween = boss_face.create_tween()
	_hurt_tween.tween_property(boss_face, "scale", Vector3(0.94, 1.1, 0.94), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(_upper_jaw, "position", Vector3.UP * 0.9, 0.12)
	_hurt_tween.parallel().tween_property(_lower_jaw, "position", Vector3.DOWN * 0.5, 0.12)
	for k in 4:   # the roar: a shudder side to side
		_hurt_tween.tween_property(boss_face, "rotation:z", 0.06 if k % 2 == 0 else -0.06, 0.05)
	_hurt_tween.tween_property(boss_face, "rotation:z", 0.0, 0.05)
	_hurt_tween.tween_property(boss_face, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(_upper_jaw, "position", Vector3.ZERO, 0.18)
	_hurt_tween.parallel().tween_property(_lower_jaw, "position", Vector3.ZERO, 0.18)
	_hurt_tween.tween_callback(func() -> void: set_boss_angry(board.boss_raging()))


## A lump of the Keeper's rubble (plate `id`, on `cell` at `depth`) dropping
## onto the shell from high above after `delay`: a grey block falling in
## (the plate drawn bigger, round the egg's middle, shrinking onto its place),
## shown for real as it lands, when `landed` is called with where.
const RUBBLE_FALL := 0.32
func drop_rubble(id: int, cell: Vector2i, depth: int, delay: float, landed: Callable) -> void:
	hidden_plates[id] = true
	var rock := make_plate(TSBoard.BLOCKER, [cell], [depth], 1.0, 0.0)
	rock.scale = Vector3.ONE * 1.6
	rock.visible = false
	add_child(rock)
	var tw := rock.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: rock.visible = true)
	tw.tween_property(rock, "scale", Vector3.ONE, RUBBLE_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		hidden_plates.erase(id)
		rock.queue_free()
		rebuild()
		landed.call(to_global(cell_transform(cell.x, cell.y, float(depth)).origin)))


## A frame on the shell at (theta, phi) -- theta from the face's front --
## `lift` off it: x along the shell to the right, y up the shell, z outward.
func _on_shell(theta: float, phi: float, cap_r: float, lift: float) -> Transform3D:
	var p := egg(_sphere_dir(theta, phi) * cap_r)
	var right := (egg(_sphere_dir(theta + 0.01, phi) * cap_r) - p).normalized()
	var up := (egg(_sphere_dir(theta, phi + 0.01) * cap_r) - p).normalized()
	var out := right.cross(up).normalized()
	if out.dot(p) < 0.0:
		out = -out
	up = out.cross(right).normalized()
	return Transform3D(Basis(right, up, out), p + out * lift)


## A squashed ball of `size` (width, height, depth) at `xf`.
func _blob(xf: Transform3D, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(xf.basis.scaled_local(size), xf.origin)
	(parent if parent != null else boss_face).add_child(mi)
	return mi


## A cone `height` tall on a base of `radius`, centred at `xf`, pointing along its y.
func _cone(xf: Transform3D, radius: float, height: float, mat: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = xf
	(parent if parent != null else boss_face).add_child(mi)

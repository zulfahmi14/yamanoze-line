class_name Passenger
extends Node3D
## A commuter with real proportions and joints, built from smooth procedural meshes.
## Pivot at the feet, faces -Z. Joints: pelvis, spine, neck, shoulders, elbows, hips, knees.
##
## opts (all optional):
##   body: "man" | "woman"     suit: Color   shirt: Color   tie: Color   skin: Color   hair: Color
##   hair_style: "short" | "long" | "bald"   seated: bool   pose: "idle"|"phone"|"sleep"|"read"
##   backpack: bool   bag_color: Color   height: float (scale, ~0.94..1.06)
##   umbrella: Color (open umbrella)   cap: Color (station staff)   cane: bool   stoop: float (bent back)

const SKIN_TONES := [Color("f1cfae"), Color("e8bf98"), Color("d9a77f"), Color("f6dcc4")]
const HAIR_TONES := [Color("1c1714"), Color("2a1f18"), Color("3b2a1e"), Color("5a5a5a"), Color("151515")]

var opts := {}
var seated := false
var facing := 0.0

var pelvis: Node3D
var spine: Node3D
var neck: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var hand_r: Node3D
var hand_l: Node3D
var head: Node3D
var umbrella: Node3D

var _lean := Vector2.ZERO
var _hold := 0.0
var _fall_tween: Tween
var _t := 0.0
var _phase := 0.0
var _pose := "idle"


func build(p_opts: Dictionary) -> Passenger:
	opts = p_opts
	seated = bool(opts.get("seated", false))
	_pose = str(opts.get("pose", "idle"))
	_phase = randf() * TAU
	var woman: bool = opts.get("body", "man") == "woman"
	var suit: Color = opts.get("suit", Color("2f3b52"))
	var shirt: Color = opts.get("shirt", Color("f4f6f8"))
	var tie: Color = opts.get("tie", Color("b03a3a"))
	var skin: Color = opts.get("skin", SKIN_TONES[0])
	var hair_c: Color = opts.get("hair", HAIR_TONES[0])
	var s: float = opts.get("height", 1.0)
	scale = Vector3.ONE * s

	var m_suit := MeshKit.mat(suit, 0.9)
	var m_trousers := MeshKit.mat(suit.darkened(0.12), 0.9)
	var m_skin := MeshKit.mat(skin, 0.6)
	var m_hair := MeshKit.mat(hair_c, 0.7)
	var m_shirt := MeshKit.mat(shirt, 0.8)
	var m_shoe := MeshKit.mat(Color("17181a"), 0.35)
	var m_legs := m_trousers if not woman else MeshKit.mat(Color("3a2e2a").lerp(skin, 0.35), 0.6)

	pelvis = _joint(self, Vector3(0, 0.94, 0))
	# --- hips / skirt
	if woman:
		var skirt_c: Color = opts.get("skirt", suit.darkened(0.1))
		MeshKit.add(pelvis, MeshKit.loft([Vector4(-0.42, 0.2, 0.15, 0), Vector4(-0.1, 0.17, 0.12, 0),
			Vector4(0.1, 0.155, 0.11, 0)], 16, true, false), MeshKit.mat(skirt_c, 0.9))
	else:
		MeshKit.add(pelvis, MeshKit.loft([Vector4(-0.1, 0.15, 0.11, 0), Vector4(0.05, 0.16, 0.115, 0),
			Vector4(0.12, 0.155, 0.11, 0)], 16, true, false), m_trousers)
	# --- legs
	hip_l = _leg(-0.085, m_legs, m_shoe, woman)
	hip_r = _leg(0.085, m_legs, m_shoe, woman)
	knee_l = hip_l.get_child(hip_l.get_child_count() - 1)
	knee_r = hip_r.get_child(hip_r.get_child_count() - 1)

	# --- torso (jacket or blouse+jacket)
	spine = _joint(pelvis, Vector3(0, 0.02, 0))
	var waist := 0.15 if not woman else 0.13
	MeshKit.add(spine, MeshKit.loft([
		Vector4(-0.12, 0.175, 0.125, 0.0),
		Vector4(0.12, waist, 0.11, 0.0),
		Vector4(0.3, 0.19 if not woman else 0.17, 0.125, -0.005),
		Vector4(0.42, 0.205 if not woman else 0.18, 0.115, 0.0),
		Vector4(0.48, 0.17, 0.095, 0.01),
		Vector4(0.52, 0.07, 0.06, 0.01)], 18), m_suit)
	# shirt V + tie on the front (seen on passengers facing you)
	MeshKit.add(spine, MeshKit.box(Vector3(0.09, 0.2, 0.01)), m_shirt, Vector3(0, 0.39, -0.112), Vector3(-0.12, 0, 0))
	if not woman:
		MeshKit.add(spine, MeshKit.box(Vector3(0.035, 0.22, 0.012)), MeshKit.mat(tie, 0.6), Vector3(0, 0.35, -0.118), Vector3(-0.12, 0, 0))
	# jacket back seam (what the camera sees on the player)
	MeshKit.add(spine, MeshKit.box(Vector3(0.006, 0.4, 0.006)), MeshKit.mat(suit.darkened(0.3)), Vector3(0, 0.2, 0.13))
	if bool(opts.get("backpack", false)):
		var bag: Color = opts.get("bag_color", Color("2b2f36"))
		var mb := MeshKit.mat(bag, 0.8)
		var pack := MeshKit.add(spine, MeshKit.loft([Vector4(0.0, 0.15, 0.07, 0), Vector4(0.05, 0.16, 0.08, 0),
			Vector4(0.33, 0.155, 0.075, 0), Vector4(0.38, 0.13, 0.06, 0)], 14), mb, Vector3(0, 0.06, 0.2))
		pack.name = "Backpack"
		MeshKit.add(spine, MeshKit.box(Vector3(0.22, 0.12, 0.03)), MeshKit.mat(bag.lightened(0.12), 0.8), Vector3(0, 0.15, 0.275))
		for sx in [-0.1, 0.1]:
			MeshKit.add(spine, MeshKit.box(Vector3(0.045, 0.32, 0.02)), mb, Vector3(sx, 0.3, 0.12), Vector3(0.25, 0, 0))

	# --- neck & head
	neck = _joint(spine, Vector3(0, 0.5, 0.0))
	MeshKit.add(neck, MeshKit.cyl(0.05, 0.045, 0.1), m_skin, Vector3(0, 0.04, 0))
	MeshKit.add(neck, MeshKit.loft([Vector4(-0.01, 0.07, 0.065, 0), Vector4(0.03, 0.065, 0.06, 0)], 12, false, false),
		m_shirt, Vector3(0, 0.0, 0))  # shirt collar
	head = _joint(neck, Vector3(0, 0.15, -0.01))
	MeshKit.add(head, MeshKit.sphere(0.105, 20), m_skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.93, 1.12, 1.0))
	MeshKit.add(head, MeshKit.sphere(0.03, 8), m_skin, Vector3(0, -0.075, -0.035), Vector3.ZERO, Vector3(1.8, 1.0, 1.4))  # jaw
	for sx in [-1.0, 1.0]:
		MeshKit.add(head, MeshKit.sphere(0.025, 8), m_skin, Vector3(sx * 0.098, 0.0, 0.005), Vector3.ZERO, Vector3(0.5, 1.0, 0.8))
		MeshKit.add(head, MeshKit.sphere(0.011, 6), MeshKit.mat(Color("1a1a1a"), 0.3), Vector3(sx * 0.037, 0.018, -0.097))
	MeshKit.add(head, MeshKit.sphere(0.017, 8), m_skin, Vector3(0, -0.012, -0.105), Vector3.ZERO, Vector3(0.8, 1.2, 1.0))
	var style: String = opts.get("hair_style", "long" if woman else "short")
	if style != "bald":
		MeshKit.add(head, MeshKit.sphere(0.112, 18), m_hair, Vector3(0, 0.022, 0.018), Vector3.ZERO, Vector3(0.95, 1.08, 1.0))
		if style == "long":
			MeshKit.add(head, MeshKit.loft([Vector4(-0.2, 0.1, 0.06, 0.05), Vector4(-0.05, 0.11, 0.08, 0.04),
				Vector4(0.05, 0.11, 0.09, 0.02)], 14), m_hair)
	else:
		MeshKit.add(head, MeshKit.sphere(0.108, 16), m_hair, Vector3(0, -0.02, 0.03), Vector3.ZERO, Vector3(1.0, 0.7, 0.95))

	# --- arms
	shoulder_l = _arm(-1.0, m_suit, m_skin, m_shirt)
	shoulder_r = _arm(1.0, m_suit, m_skin, m_shirt)
	elbow_l = shoulder_l.get_meta("elbow")
	elbow_r = shoulder_r.get_meta("elbow")
	hand_r = elbow_r.get_meta("hand")
	hand_l = elbow_l.get_meta("hand")
	_accessories()

	if seated:
		pelvis.position.y = 0.5
		for h in [hip_l, hip_r]:
			h.rotation.x = 1.5
		for k in [knee_l, knee_r]:
			k.rotation.x = -1.45
		spine.rotation.x = 0.12
	_apply_pose()
	rotation.y = facing
	return self


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j


func _leg(x: float, m_leg: Material, m_shoe: Material, woman: bool) -> Node3D:
	var hip := _joint(pelvis, Vector3(x, 0.0, 0))
	var r := 0.075 if not woman else 0.06
	MeshKit.add(hip, MeshKit.cyl(r * 0.85, r, 0.44), m_leg, Vector3(0, -0.22, 0))
	var knee := _joint(hip, Vector3(0, -0.43, 0))
	MeshKit.add(knee, MeshKit.sphere(r * 0.85, 10), m_leg)
	MeshKit.add(knee, MeshKit.cyl(r * 0.62, r * 0.85, 0.44), m_leg, Vector3(0, -0.22, 0))
	MeshKit.add(knee, MeshKit.sphere(0.06, 12), m_shoe, Vector3(0, -0.47, -0.04), Vector3.ZERO, Vector3(0.85, 0.6, 2.0))
	return hip


func _arm(side: float, m_sleeve: Material, m_skin: Material, m_cuff: Material) -> Node3D:
	var sh := _joint(spine, Vector3(side * 0.2, 0.43, 0.0))
	MeshKit.add(sh, MeshKit.sphere(0.07, 12), m_sleeve)
	MeshKit.add(sh, MeshKit.cyl(0.05, 0.062, 0.3), m_sleeve, Vector3(0, -0.15, 0))
	var el := _joint(sh, Vector3(0, -0.3, 0))
	MeshKit.add(el, MeshKit.sphere(0.05, 10), m_sleeve)
	MeshKit.add(el, MeshKit.cyl(0.043, 0.05, 0.26), m_sleeve, Vector3(0, -0.13, 0))
	MeshKit.add(el, MeshKit.cyl(0.038, 0.038, 0.025), m_cuff, Vector3(0, -0.265, 0))
	var hand := _joint(el, Vector3(0, -0.28, 0))
	MeshKit.add(hand, MeshKit.sphere(0.045, 10), m_skin, Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(0.6, 1.15, 0.9))
	el.set_meta("hand", hand)
	sh.set_meta("elbow", el)
	return sh


func _accessories() -> void:
	if opts.has("cap"):
		var mc := MeshKit.mat(opts.cap, 0.7)
		MeshKit.add(head, MeshKit.cyl(0.112, 0.105, 0.07, 16), mc, Vector3(0, 0.075, 0.01))
		MeshKit.add(head, MeshKit.cyl(0.07, 0.07, 0.012, 12), MeshKit.mat(Color("1b1f24"), 0.4),
			Vector3(0, 0.05, -0.1), Vector3.ZERO, Vector3(1.3, 1.0, 1.0))
		MeshKit.add(head, MeshKit.box(Vector3(0.05, 0.03, 0.01)), MeshKit.mat(UI.YELLOW, 0.5), Vector3(0, 0.08, -0.105))
	if opts.has("umbrella"):
		umbrella = Node3D.new()
		umbrella.position = Vector3(0.22, 0.28, -0.2)
		spine.add_child(umbrella)
		MeshKit.add(umbrella, MeshKit.cyl(0.01, 0.01, 0.8), MeshKit.mat(Color("2b2f36"), 0.4), Vector3(0, 0.4, 0))
		# canopy: wide rim at the bottom, narrow tip at the top (a cone opening downward)
		var canopy: StandardMaterial3D = MeshKit.mat(opts.umbrella, 0.35).duplicate()
		canopy.cull_mode = BaseMaterial3D.CULL_DISABLED
		MeshKit.add(umbrella, MeshKit.cyl(0.56, 0.03, 0.22, 16), canopy, Vector3(0, 0.82, 0))
		MeshKit.add(umbrella, MeshKit.cyl(0.012, 0.004, 0.08), MeshKit.mat(Color("2b2f36"), 0.4), Vector3(0, 0.97, 0))
		shoulder_r.rotation = Vector3(0.75, 0, -0.1)
		elbow_r.rotation = Vector3(1.1, 0, 0)
	if bool(opts.get("cane", false)):
		MeshKit.add(hand_l, MeshKit.cyl(0.012, 0.012, 0.85), MeshKit.mat(Color("5a3e2b"), 0.6), Vector3(0, -0.4, -0.05))
	if opts.has("stoop"):
		spine.rotation.x = -float(opts.stoop)
		neck.rotation.x = float(opts.stoop) * 0.6


## Walking / running: legs swing, arms swing opposite (unless busy), small bounce.
## phase in radians, amount 0..1, run = longer strides, bent arms, leaning forward.
func walk_cycle(phase: float, amount: float, run := false) -> void:
	if seated or hip_l == null:
		return
	var sw := sin(phase)
	var leg := amount * (0.85 if run else 0.45)
	hip_l.rotation.x = sw * leg
	hip_r.rotation.x = -sw * leg
	knee_l.rotation.x = -(0.1 + maxf(0.0, cos(phase))) * leg * (1.5 if run else 0.9)
	knee_r.rotation.x = -(0.1 + maxf(0.0, -cos(phase))) * leg * (1.5 if run else 0.9)
	pelvis.position.y = 0.94 - absf(cos(phase)) * (0.05 if run else 0.02) * amount
	if _pose == "idle" and umbrella == null:
		var arm := amount * (0.75 if run else 0.35)
		shoulder_l.rotation.x = -sw * arm
		shoulder_r.rotation.x = sw * arm
		elbow_l.rotation.x = lerpf(0.15, 1.35, amount if run else 0.2)
		elbow_r.rotation.x = elbow_l.rotation.x
	if run:
		spine.rotation.x = -0.28 * amount
	elif not opts.has("stoop"):
		spine.rotation.x = 0.0


func _apply_pose() -> void:
	match _pose:
		"phone", "read":
			for sh in [shoulder_l, shoulder_r]:
				sh.rotation = Vector3(0.35 if not seated else 0.25, 0, 0)
			shoulder_l.rotation.z = 0.12
			shoulder_r.rotation.z = -0.12
			elbow_l.rotation = Vector3(1.35, 0, 0.25)
			elbow_r.rotation = Vector3(1.35, 0, -0.25)
			neck.rotation.x = -0.45
			var item := MeshKit.box(Vector3(0.075, 0.15, 0.01) if _pose == "phone" else Vector3(0.2, 0.15, 0.03))
			var mat := MeshKit.emissive(Color("9fd3ff"), 0.6) if _pose == "phone" else MeshKit.mat(Color("e8dcc0"))
			MeshKit.add(hand_r, item, mat, Vector3(-0.05 if _pose == "read" else -0.02, -0.07, -0.02), Vector3(-0.6, 0, 0))
		"sleep":
			neck.rotation = Vector3(-0.55, 0, 0.35)
			shoulder_l.rotation = Vector3(0.3, 0, 0.1)
			shoulder_r.rotation = Vector3(0.3, 0, -0.1)
			elbow_l.rotation.x = 0.9
			elbow_r.rotation.x = 0.9
		_:
			shoulder_l.rotation.z = -0.08
			shoulder_r.rotation.z = 0.08
			if seated:
				shoulder_l.rotation.x = 0.3
				shoulder_r.rotation.x = 0.3
				elbow_l.rotation.x = 0.9
				elbow_r.rotation.x = 0.9


func _process(delta: float) -> void:
	# breathing, tiny head motion: makes everyone feel alive
	_t += delta
	if spine and not seated:
		spine.scale.y = 1.0 + sin(_t * 1.6 + _phase) * 0.006
	if neck and _pose == "idle":
		neck.rotation.y = sin(_t * 0.35 + _phase) * 0.12


# ------------------------------------------------------------------ player API

## theta.x = lean right (+), theta.y = lean forward (+). Ankles + a little counter-bend at the waist.
func set_lean(theta: Vector2) -> void:
	_lean = theta
	rotation.z = -theta.x * 0.85
	rotation.x = -theta.y * 0.85
	if spine:
		spine.rotation.z = theta.x * 0.25  # people bend the upper body back toward upright
		spine.rotation.x = theta.y * 0.2


## Arms out to balance (danger 0..1), or right hand up on the strap. Knees soften with danger.
func update_arms(danger: float, holding: bool, delta: float) -> void:
	if seated or shoulder_l == null:
		return
	_hold = move_toward(_hold, 1.0 if holding else 0.0, delta * 6.0)
	var out := lerpf(0.08, 1.2, danger)
	var bias := clampf(_lean.x * 1.5, -0.5, 0.5)
	shoulder_l.rotation.z = -out + bias
	elbow_l.rotation.x = lerpf(0.15, 0.5, danger)
	# right arm: balance -> reach up to the strap above-right
	shoulder_r.rotation.z = lerpf(out + bias, 2.45, _hold)
	shoulder_r.rotation.x = lerpf(0.0, -0.1, _hold)
	elbow_r.rotation.x = lerpf(lerpf(0.15, 0.5, danger), 0.0, _hold)
	elbow_r.rotation.z = lerpf(0.0, -0.35, _hold)
	var bend := danger * 0.25
	for h in [hip_l, hip_r]:
		h.rotation.x = bend
	for k in [knee_l, knee_r]:
		k.rotation.x = -bend * 2.0
	pelvis.position.y = 0.94 - bend * 0.08


func passive_sway(push: Vector2, amount: float) -> void:
	var r := Vector3(-push.y * 0.025 * amount, 0, -push.x * 0.035 * amount)
	# NPCs are rotated by `facing`, so express the sway in their local frame.
	var local := Basis(Vector3.UP, -facing) * r
	rotation = Vector3(local.x, facing, local.z)


func fall(dir: Vector2) -> void:
	if _fall_tween:
		_fall_tween.kill()
	var d := dir.normalized() if dir.length() > 0.01 else Vector2(1, 0)
	_fall_tween = create_tween().set_parallel(true)
	_fall_tween.tween_property(self, "rotation:z", -d.x * 1.3, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(self, "rotation:x", -d.y * 1.3, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(shoulder_l, "rotation:z", -2.3, 0.35)
	_fall_tween.tween_property(shoulder_r, "rotation:z", 2.3, 0.35)
	for k in [knee_l, knee_r]:
		_fall_tween.tween_property(k, "rotation:x", -0.8, 0.4)
	_fall_tween.tween_property(neck, "rotation:x", 0.4, 0.4)


func reset_pose() -> void:
	if _fall_tween:
		_fall_tween.kill()
	rotation = Vector3(0, facing, 0)

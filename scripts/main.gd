extends Node3D

const ROAD_LENGTH: float = 90.0
const GROUP_Z: float = -6.0
const SAMP_RADIUS: float = 15.0
const FBI_X: float = 200.0
const WALK_DURATION: float = 4.0


class CharacterRig:
	extends Node3D
	var display_name: String = ""
	var node_body: Node3D
	var node_left_leg: Node3D
	var node_right_leg: Node3D
	var node_left_arm: Node3D
	var node_right_arm: Node3D
	var node_name_label: Label3D
	var node_chat_label: Label3D
	var home_position: Vector3 = Vector3.ZERO
	var walk_target: Vector3 = Vector3.ZERO
	var walk_progress: float = 0.0
	var is_walking: bool = false


class TimelineEvent:
	var time: float = 0.0
	var action: Callable = Callable()
	var fired: bool = false


var node_camera: Camera3D
var node_flashlight: SpotLight3D
var node_hud_layer: CanvasLayer
var node_chat_log: RichTextLabel
var node_hud_label: Label
var node_fade_rect: ColorRect
var node_filter_rect: ColorRect
var node_inspection_panel: PanelContainer
var node_inspection_text: Label
var node_prompt_label: Label
var node_system_label: Label3D
var node_ic_label: Label3D
var node_radio_label: Label3D
var node_air_label: Label3D
var node_samp_sphere: MeshInstance3D
var node_sound_sphere: MeshInstance3D
var node_johnny: CharacterRig
var node_butch: CharacterRig
var node_steve: CharacterRig
var node_fletcher: CharacterRig
var node_luka: CharacterRig
var node_victim: CharacterRig
var node_fbi_rigs: Array[CharacterRig] = []
var node_evidence: Array[Node3D] = []
var node_fbi_panel_mats: Array[StandardMaterial3D] = []
var node_fbi_panel_positions: Array[Vector3] = []
var node_safe: Node3D
var node_timeline: Array[TimelineEvent] = []
var node_fade_tween: Tween
var node_walk_time: float = 0.0
var node_scene_time: float = 0.0
var node_view_index: int = 0
var node_act: int = 0
var node_filter_enabled: bool = true
var node_flashlight_enabled: bool = true
var node_mouse_held: bool = false
var node_shout_time: float = 0.0
var node_evidence_titles: Array[String] = []
var node_evidence_texts: Array[String] = []
var node_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var node_camera_positions: Array[Vector3] = []
var node_camera_targets: Array[Vector3] = []
var node_inspected_index: int = -1
var node_hud_star_on: bool = true
var node_blink_time: float = 0.0


func _ready() -> void:
	node_rng.seed = 2006
	_build_environment()
	_build_street()
	_build_buildings()
	_build_lamps()
	_build_motorcycle()
	_build_characters()
	_build_fbi_room()
	_build_ui()
	_build_camera()
	_build_timeline()
	_restart_timeline()


func _build_environment() -> void:
	var sky: Sky = Sky.new()
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.015, 0.025, 0.08)
	sky_material.sky_horizon_color = Color(0.12, 0.08, 0.13)
	sky_material.ground_bottom_color = Color(0.01, 0.01, 0.02)
	sky_material.ground_horizon_color = Color(0.06, 0.05, 0.08)
	sky.sky_material = sky_material
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.45
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = 0.65
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50.0, -25.0, 0.0)
	moon.light_color = Color(0.56, 0.66, 0.95)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	add_child(moon)


func _build_street() -> void:
	helper_box(
		self,
		Vector3(130.0, 0.2, 60.0),
		Vector3(0.0, -0.16, 0.0),
		helper_mat(Color(0.025, 0.027, 0.035))
	)
	helper_box(
		self, Vector3(ROAD_LENGTH, 0.1, 8.0), Vector3.ZERO, helper_mat(Color(0.075, 0.078, 0.085))
	)
	for side: float in [-1.0, 1.0]:
		var sidewalk_z: float = side * 6.0
		helper_box(
			self,
			Vector3(ROAD_LENGTH, 0.18, 4.0),
			Vector3(0.0, 0.03, sidewalk_z),
			helper_mat(Color(0.17, 0.17, 0.18))
		)
		helper_box(
			self,
			Vector3(ROAD_LENGTH, 0.25, 0.25),
			Vector3(0.0, 0.04, side * 4.125),
			helper_mat(Color(0.32, 0.31, 0.28))
		)
		helper_box(
			self,
			Vector3(ROAD_LENGTH, 0.025, 0.12),
			Vector3(0.0, 0.065, side * 3.55),
			helper_mat(Color(0.8, 0.78, 0.65))
		)
	for i: int in range(22):
		var x: float = -43.0 + float(i) * 4.1
		helper_box(
			self,
			Vector3(2.0, 0.025, 0.14),
			Vector3(x, 0.065, 0.0),
			helper_mat(Color(0.9, 0.72, 0.18))
		)


func _build_buildings() -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in range(6):
			var x: float = -38.0 + float(i) * 15.0
			var center: Vector3 = Vector3(x, 0.0, side * 13.0)
			var size: Vector3 = Vector3(13.5, 9.0 + float(i % 3) * 2.0, 9.0)
			var combiner: CSGCombiner3D = CSGCombiner3D.new()
			combiner.position = Vector3(center.x, size.y * 0.5, center.z)
			add_child(combiner)
			helper_box(
				combiner,
				size,
				Vector3.ZERO,
				helper_mat(Color(0.15 + float(i % 2) * 0.04, 0.15, 0.18))
			)
			for col: int in range(3):
				for row: int in range(2):
					var cut: CSGBox3D = helper_box(
						combiner,
						Vector3(1.8, 1.7, 9.4),
						Vector3(-4.0 + float(col) * 4.0, 2.0 + float(row) * 3.2, 0.0),
						helper_mat(Color.BLACK)
					)
					cut.operation = CSGShape3D.OPERATION_SUBTRACTION
					var window_z: float = -side * 4.45
					var window: MeshInstance3D = helper_box_mesh(
						combiner,
						Vector3(1.65, 1.55, 0.05),
						Vector3(-4.0 + float(col) * 4.0, 2.0 + float(row) * 3.2, window_z),
						helper_emissive_mat(Color(1.0, 0.63, 0.3), 1.0)
					)
					window.rotation_degrees.y = 0.0 if side < 0.0 else 180.0


func _build_lamps() -> void:
	for x: float in [-12.0, 0.0, 12.0]:
		var root: Node3D = Node3D.new()
		root.position = Vector3(x, 0.1, 5.3)
		add_child(root)
		helper_cylinder(
			root, 0.11, 5.2, Vector3(0.0, 2.6, 0.0), helper_mat(Color(0.08, 0.08, 0.09))
		)
		helper_box(
			root,
			Vector3(0.16, 0.1, 1.35),
			Vector3(0.0, 5.1, -0.6),
			helper_mat(Color(0.08, 0.08, 0.09))
		)
		helper_sphere(
			root, 0.12, Vector3(0.0, 5.0, -1.15), helper_emissive_mat(Color(1.0, 0.58, 0.25), 2.0)
		)
		var light: OmniLight3D = OmniLight3D.new()
		light.position = Vector3(0.0, 4.9, -1.1)
		light.light_color = Color(1.0, 0.58, 0.28)
		light.light_energy = 2.0
		light.omni_range = 14.0
		light.shadow_enabled = true
		root.add_child(light)


func _build_motorcycle() -> void:
	var bike: Node3D = Node3D.new()
	bike.position = Vector3(2.0, 0.05, -3.1)
	bike.rotation_degrees.y = -25.0
	add_child(bike)
	var black: StandardMaterial3D = helper_mat(Color(0.025, 0.025, 0.03))
	var red: StandardMaterial3D = helper_mat(Color(0.55, 0.05, 0.06), 0.35)
	for wheel_x: float in [-0.72, 0.72]:
		var wheel: CSGCylinder3D = helper_cylinder(
			bike, 0.32, 0.12, Vector3(wheel_x, 0.08, 0.0), black
		)
		wheel.rotation_degrees.x = 90.0
		helper_cylinder(
			bike, 0.09, 0.16, Vector3(wheel_x, 0.08, 0.0), helper_mat(Color(0.65, 0.67, 0.7))
		)
		helper_box(bike, Vector3(1.0, 0.13, 0.17), Vector3.ZERO, red)
		helper_box(bike, Vector3(0.38, 0.18, 0.28), Vector3(0.1, 0.18, 0.0), red)
		helper_box(bike, Vector3(0.42, 0.08, 0.24), Vector3(-0.35, 0.23, 0.0), black)
	var victim: CharacterRig = _make_character(
		"Пострадавший",
		Vector3(2.9, 0.12, -2.5),
		Color(0.66, 0.47, 0.34),
		Color(0.25, 0.27, 0.3),
		Color(0.15, 0.16, 0.18),
		false,
		false,
		Color.BLACK
	)
	victim.rotation_degrees = Vector3(0.0, -30.0, 90.0)
	node_victim = victim
	helper_cylinder(
		self, 0.42, 0.015, Vector3(2.8, 0.05, -2.5), helper_mat(Color(0.12, 0.015, 0.02))
	)
	var bike_marker: Node3D = Node3D.new()
	bike_marker.position = Vector3(2.2, 0.25, -3.0)
	add_child(bike_marker)
	node_evidence.append(bike_marker)
	node_evidence_titles.append("Улика #1")
	(
		node_evidence_texts
		. append(
			"Улика #1: Вызов /callw (полиция и медики) оформлен до приезда Luka Stryker. Помех отыгрышу нет."
		)
	)


func _build_characters() -> void:
	node_johnny = _make_character(
		"Johnny Caldwell",
		Vector3(-1.6, 0.12, GROUP_Z),
		Color(0.78, 0.53, 0.4),
		Color(0.12, 0.3, 0.68),
		Color(0.1, 0.1, 0.12),
		true,
		false,
		Color.BLACK
	)
	node_butch = _make_character(
		"Butch Callaghan",
		Vector3(0.4, 0.12, GROUP_Z - 0.4),
		Color(0.72, 0.48, 0.34),
		Color(0.2, 0.48, 0.22),
		Color(0.22, 0.2, 0.15),
		true,
		false,
		Color.BLACK
	)
	node_steve = _make_character(
		"Steve Bins",
		Vector3(2.35, 0.12, GROUP_Z),
		Color(0.58, 0.38, 0.29),
		Color(0.68, 0.68, 0.7),
		Color(0.25, 0.27, 0.3),
		true,
		false,
		Color.BLACK
	)
	node_fletcher = _make_character(
		"Fletcher Cormier",
		Vector3(0.7, 0.12, GROUP_Z + 1.0),
		Color(0.88, 0.72, 0.58),
		Color(0.5, 0.18, 0.43),
		Color(0.16, 0.16, 0.2),
		true,
		false,
		Color.BLACK
	)
	node_luka = _make_character(
		"Luka Stryker",
		Vector3(14.0, 0.12, GROUP_Z),
		Color(0.8, 0.54, 0.4),
		Color(0.82, 0.43, 0.1),
		Color(0.1, 0.1, 0.12),
		true,
		false,
		Color.BLACK
	)
	node_luka.walk_target = Vector3(-0.6, 0.12, GROUP_Z - 0.2)
	var phone: MeshInstance3D = helper_box_mesh(
		node_johnny.node_right_arm,
		Vector3(0.09, 0.16, 0.04),
		Vector3(0.0, -0.62, -0.08),
		helper_mat(Color(0.025, 0.025, 0.03))
	)
	phone.name = "Phone"
	var radio: Node3D = Node3D.new()
	radio.position = Vector3(-3.8, 0.18, -5.7)
	add_child(radio)
	helper_box(radio, Vector3(0.8, 0.35, 0.28), Vector3.ZERO, helper_mat(Color(0.07, 0.075, 0.08)))
	helper_cylinder(
		radio, 0.11, 0.04, Vector3(-0.2, 0.0, -0.16), helper_mat(Color(0.32, 0.33, 0.35))
	)
	helper_cylinder(
		radio, 0.11, 0.04, Vector3(0.2, 0.0, -0.16), helper_mat(Color(0.32, 0.33, 0.35))
	)
	helper_label3d(
		radio,
		"FM 104.8 - IDA KOCH LIVE | Лучше звоните Солу",
		12,
		Color(1.0, 0.85, 0.36),
		Vector3(0.0, 0.24, -0.16),
		500.0
	)
	_register_evidence(
		radio,
		"Пасхалка #1",
		"Улика #2 (Радио): Прямой эфир с Ida Koch. Естественная реакция уличной компании в сеттинге США."
	)
	node_radio_label = helper_label3d(
		node_johnny, "", 38, Color(0.5, 1.0, 0.62), Vector3(0.4, 1.8, 0.0), 900.0
	)
	node_radio_label.visible = false
	node_system_label = helper_label3d(
		self, "", 38, Color(0.4, 1.0, 0.5), Vector3(0.0, 5.6, GROUP_Z), 1000.0
	)
	node_system_label.visible = false
	node_ic_label = helper_label3d(
		self, "", 34, Color(0.5, 0.9, 1.0), Vector3(0.0, 4.7, GROUP_Z), 1100.0
	)
	node_ic_label.visible = false
	node_air_label = helper_label3d(
		self, "", 64, Color(1.0, 0.62, 0.25), Vector3(0.0, 9.0, -8.0), 1800.0
	)
	node_air_label.visible = false
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = SAMP_RADIUS
	sphere_mesh.height = SAMP_RADIUS * 2.0
	sphere_mesh.radial_segments = 48
	sphere_mesh.rings = 24
	var sphere_material: StandardMaterial3D = helper_mat(Color(0.18, 0.45, 1.0, 0.08))
	sphere_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node_samp_sphere = MeshInstance3D.new()
	node_samp_sphere.mesh = sphere_mesh
	node_samp_sphere.material_override = sphere_material
	node_samp_sphere.position = Vector3(0.0, 1.4, GROUP_Z)
	add_child(node_samp_sphere)


func _make_character(
	char_name: String,
	pos: Vector3,
	skin: Color,
	shirt: Color,
	pants: Color,
	wear_cap: bool,
	with_tie: bool,
	tie_color: Color
) -> CharacterRig:
	var rig: CharacterRig = CharacterRig.new()
	rig.display_name = char_name
	rig.position = pos
	rig.home_position = pos
	add_child(rig)
	rig.node_body = Node3D.new()
	rig.add_child(rig.node_body)
	var pants_material: StandardMaterial3D = helper_mat(pants)
	var shirt_material: StandardMaterial3D = helper_mat(shirt)
	rig.node_left_leg = helper_limb(
		rig.node_body, Vector3(-0.11, 0.95, 0.0), 0.09, 0.95, pants_material
	)
	rig.node_right_leg = helper_limb(
		rig.node_body, Vector3(0.11, 0.95, 0.0), 0.09, 0.95, pants_material
	)
	helper_capsule(rig.node_body, 0.17, 0.8, Vector3(0.0, 1.32, 0.0), shirt_material)
	rig.node_left_arm = helper_limb(
		rig.node_body, Vector3(-0.26, 1.6, 0.0), 0.06, 0.72, shirt_material
	)
	rig.node_right_arm = helper_limb(
		rig.node_body, Vector3(0.26, 1.6, 0.0), 0.06, 0.72, shirt_material
	)
	helper_sphere(rig.node_body, 0.14, Vector3(0.0, 1.9, 0.0), helper_mat(skin))
	if wear_cap:
		helper_sphere(rig.node_body, 0.15, Vector3(0.0, 1.97, 0.01), helper_mat(Color(0.04, 0.04, 0.05))).scale = Vector3(
			1.0, 0.55, 1.0
		)
	if with_tie:
		helper_box(
			rig.node_body,
			Vector3(0.07, 0.3, 0.03),
			Vector3(0.0, 1.42, -0.16),
			helper_mat(tie_color)
		)
	rig.node_name_label = helper_label3d(
		rig, char_name, 32, Color.WHITE, Vector3(0.0, 2.35, 0.0), 500.0
	)
	rig.node_chat_label = helper_label3d(rig, "", 42, Color.WHITE, Vector3(0.0, 3.0, 0.0), 900.0)
	rig.node_chat_label.visible = false
	return rig


func _build_fbi_room() -> void:
	var wall: StandardMaterial3D = helper_mat(Color(0.12, 0.13, 0.15))
	var carpet: StandardMaterial3D = helper_mat(Color(0.08, 0.085, 0.1))
	helper_box(self, Vector3(17.0, 0.2, 15.0), Vector3(FBI_X, -0.1, 0.0), carpet)
	for z: float in [-7.2, 7.2]:
		helper_box(self, Vector3(17.0, 5.0, 0.3), Vector3(FBI_X, 2.5, z), wall)
	for x: float in [FBI_X - 8.4, FBI_X + 8.4]:
		helper_box(self, Vector3(0.3, 5.0, 14.4), Vector3(x, 2.5, 0.0), wall)
	helper_box(
		self,
		Vector3(17.0, 0.2, 15.0),
		Vector3(FBI_X, 5.0, 0.0),
		helper_mat(Color(0.16, 0.17, 0.19))
	)
	for x: float in [FBI_X - 3.7, FBI_X, FBI_X + 3.7]:
		for z: float in [-3.0, 3.0]:
			var light: OmniLight3D = OmniLight3D.new()
			light.position = Vector3(x, 4.5, z)
			light.light_color = Color(0.82, 0.9, 1.0)
			light.light_energy = 1.2
			light.omni_range = 12.0
			light.shadow_enabled = true
			add_child(light)
			helper_box(
				self,
				Vector3(2.3, 0.08, 0.8),
				Vector3(x, 4.78, z),
				helper_emissive_mat(Color(0.8, 0.9, 1.0), 1.8)
			)
	var wood: StandardMaterial3D = helper_mat(Color(0.17, 0.09, 0.05), 0.5)
	helper_box(self, Vector3(2.0, 0.14, 6.5), Vector3(FBI_X, 0.78, 0.0), wood)
	helper_box(self, Vector3(0.35, 0.7, 1.6), Vector3(FBI_X, 0.35, -2.0), wood)
	helper_box(self, Vector3(0.35, 0.7, 1.6), Vector3(FBI_X, 0.35, 2.0), wood)
	_build_fbi_characters()
	_build_fbi_screen()
	_build_fbi_evidence()
	_build_safe()


func _build_fbi_characters() -> void:
	var names: Array[String] = [
		"Johnny Caldwell",
		"Butch Callaghan",
		"Steve Bins",
		"Fletcher Cormier",
		"Luka Stryker",
		"Erling Aasgaard"
	]
	var skins: Array[Color] = [
		Color(0.78, 0.53, 0.4),
		Color(0.72, 0.48, 0.34),
		Color(0.58, 0.38, 0.29),
		Color(0.88, 0.72, 0.58),
		Color(0.8, 0.54, 0.4),
		Color(0.66, 0.47, 0.34)
	]
	for i: int in range(6):
		var side: float = -1.0 if i < 3 else 1.0
		var z: float = float(i % 3) * 2.0 - 2.0
		var chair: Vector3 = Vector3(FBI_X + side * 3.0, 0.0, z)
		helper_box(
			self,
			Vector3(0.55, 0.08, 0.55),
			Vector3(chair.x, 0.48, chair.z),
			helper_mat(Color(0.07, 0.07, 0.08))
		)
		helper_box(
			self,
			Vector3(0.08, 0.6, 0.55),
			Vector3(chair.x + side * 0.25, 0.78, chair.z),
			helper_mat(Color(0.07, 0.07, 0.08))
		)
		var suit: CharacterRig = _make_character(
			names[i],
			Vector3(FBI_X + side * 2.0, 0.0, z),
			skins[i],
			Color(0.91, 0.92, 0.94),
			Color(0.035, 0.04, 0.05),
			false,
			true,
			Color(0.35, 0.05, 0.06)
		)
		suit.rotation.y = PI if side < 0.0 else 0.0
		node_fbi_rigs.append(suit)


func _build_fbi_screen() -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(FBI_X, 0.0, -6.9)
	add_child(root)
	helper_quad(
		root,
		Vector2(12.0, 4.1),
		Vector3(0.0, 2.9, 0.0),
		helper_emissive_mat(Color(0.035, 0.07, 0.14), 1.2)
	)
	helper_label3d(
		root,
		"FEDERAL BUREAU OF INVESTIGATION - CASE FILE #2026-KOCH",
		30,
		Color(0.76, 0.9, 1.0),
		Vector3(0.0, 4.5, 0.04),
		1500.0
	)
	var titles: Array[String] = ["ПУНКТ 2.1 / /callw", "IC-ПОВОД И КОНТЕКСТ", "КОНФЛИКТ ИНТЕРЕСОВ"]
	var bodies: Array[String] = [
		"Полиция и медики вызваны через /callw до приезда Luka Stryker. Ни один из 6 закрытых подпунктов п. 2.1 не нарушен; несоответствие роли относится к п. 2.2, который не вменялся. Квента полностью соблюдена.",
		"Системное радио с Ida Koch (в США созвучно с cock). Удлинение букв было неудачной передачей интонации в диалоге Johnny_Coldwell → Butch_Callaghan → Luka_Stryker, а не отсылкой к ролику.",
		"hoodhero ↔ махи ↔ EBK TALIBAN; общие статусы EBK OFFICIAL. Оффтоп постороннего EBK TalibanChaseEm по п. 3.4 правил форума и требование увеличить срок за аргументированную защиту."
	]
	for i: int in range(3):
		var px: float = -3.9 + float(i) * 3.9
		var material: StandardMaterial3D = helper_emissive_mat(Color(0.08, 0.12, 0.17), 1.2)
		helper_quad(root, Vector2(3.55, 2.55), Vector3(px, 2.35, 0.04), material)
		helper_label3d(root, titles[i], 17, Color(0.38, 0.9, 1.0), Vector3(px, 3.28, 0.08), 490.0)
		helper_label3d(root, bodies[i], 14, Color(0.95, 0.96, 1.0), Vector3(px, 2.25, 0.08), 500.0)
		node_fbi_panel_mats.append(material)
		node_fbi_panel_positions.append(Vector3(FBI_X + px, 2.35, -6.8))


func _build_fbi_evidence() -> void:
	var board: Node3D = Node3D.new()
	board.position = Vector3(FBI_X - 7.9, 2.3, 0.0)
	add_child(board)
	helper_box(board, Vector3(0.1, 2.2, 3.0), Vector3.ZERO, helper_mat(Color(0.22, 0.13, 0.08)))
	helper_label3d(
		board,
		"hoodhero ↔ махи\nEBK TALIBAN\n[EBK OFFICIAL]",
		22,
		Color(1.0, 0.8, 0.45),
		Vector3(0.08, 0.0, 0.0),
		500.0
	)
	_register_evidence(
		board,
		"Улика #3",
		"Улика #3 (Конфликт интересов): Связка hoodhero <-> махи <-> EBK TALIBAN [EBK OFFICIAL]."
	)
	var folder: Node3D = Node3D.new()
	folder.position = Vector3(FBI_X, 0.9, 1.0)
	add_child(folder)
	helper_box(folder, Vector3(0.8, 0.06, 0.6), Vector3.ZERO, helper_mat(Color(0.55, 0.035, 0.04)))
	helper_cylinder(
		folder, 0.13, 0.14, Vector3(0.55, 0.07, 0.0), helper_mat(Color(0.72, 0.72, 0.7))
	)
	helper_label3d(folder, "CASE FILE", 15, Color(1.0, 0.83, 0.75), Vector3(0.0, 0.1, 0.0), 250.0)
	_register_evidence(
		folder,
		"Пасхалка #2",
		"Секретное досье: Попытка увеличить срок бана за аргументированную защиту."
	)


func _build_safe() -> void:
	var safe: Node3D = Node3D.new()
	safe.position = Vector3(FBI_X + 6.7, 0.0, 5.8)
	add_child(safe)
	helper_box(
		safe,
		Vector3(1.3, 1.9, 1.0),
		Vector3.ZERO + Vector3(0.0, 0.95, 0.0),
		helper_mat(Color(0.28, 0.3, 0.34), 0.35, 0.7)
	)
	helper_box(
		safe, Vector3(0.8, 1.4, 0.06), Vector3(0.0, 0.95, -0.54), helper_mat(Color(0.18, 0.2, 0.23))
	)
	var rack: Node3D = Node3D.new()
	rack.position = Vector3(-1.3, 0.0, 0.0)
	safe.add_child(rack)
	helper_box(
		rack, Vector3(0.8, 1.8, 0.7), Vector3(0.0, 0.9, 0.0), helper_mat(Color(0.035, 0.04, 0.05))
	)
	for i: int in range(5):
		helper_box(
			rack,
			Vector3(0.42, 0.05, 0.03),
			Vector3(0.0, 0.35 + float(i) * 0.26, -0.37),
			helper_emissive_mat(Color(0.12, 0.9, 0.35), 2.0)
		)
	node_safe = safe
	_register_evidence(
		safe,
		"Пасхалка #3",
		"Пасхалка #3: Секретный архив ФБР. В серверной стойке сохранена полная хронология дела KOCH."
	)


func _register_evidence(target: Node3D, title: String, description: String) -> void:
	node_evidence.append(target)
	node_evidence_titles.append(title)
	node_evidence_texts.append(description)


func _build_ui() -> void:
	node_hud_layer = CanvasLayer.new()
	add_child(node_hud_layer)
	node_chat_log = RichTextLabel.new()
	node_chat_log.position = Vector2(16.0, 14.0)
	node_chat_log.size = Vector2(570.0, 175.0)
	node_chat_log.bbcode_enabled = true
	node_chat_log.scroll_active = false
	node_chat_log.add_theme_font_size_override("normal_font_size", 18)
	node_chat_log.add_theme_color_override("default_color", Color(0.88, 0.94, 1.0))
	node_hud_layer.add_child(node_chat_log)
	node_hud_label = Label.new()
	node_hud_label.position = Vector2(920.0, 14.0)
	node_hud_label.size = Vector2(345.0, 120.0)
	node_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	node_hud_label.add_theme_font_size_override("font_size", 22)
	node_hud_label.add_theme_color_override("font_color", Color(0.82, 0.95, 0.72))
	node_hud_layer.add_child(node_hud_label)
	var hints: Label = Label.new()
	hints.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hints.offset_left = 10.0
	hints.offset_right = -10.0
	hints.offset_top = -34.0
	hints.offset_bottom = -5.0
	hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hints.text = "WASD + ПКМ - полёт | Shift - быстрее | Tab - камеры | F - Улица / ФБР | L - фонарик | E - осмотр улики | H - вердикт | V - 16-bit | R - повтор"
	hints.add_theme_font_size_override("font_size", 16)
	hints.add_theme_color_override("font_color", Color(0.95, 0.91, 0.72))
	node_hud_layer.add_child(hints)
	node_prompt_label = Label.new()
	node_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	node_prompt_label.offset_left = -180.0
	node_prompt_label.offset_right = 180.0
	node_prompt_label.offset_top = -80.0
	node_prompt_label.offset_bottom = -46.0
	node_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node_prompt_label.add_theme_font_size_override("font_size", 22)
	node_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.45))
	node_hud_layer.add_child(node_prompt_label)
	node_inspection_panel = PanelContainer.new()
	node_inspection_panel.set_anchors_preset(Control.PRESET_CENTER)
	node_inspection_panel.offset_left = -340.0
	node_inspection_panel.offset_right = 340.0
	node_inspection_panel.offset_top = -100.0
	node_inspection_panel.offset_bottom = 100.0
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.025, 0.05, 0.94)
	panel_style.border_color = Color(0.35, 0.62, 0.95, 0.9)
	panel_style.set_border_width_all(2)
	node_inspection_panel.add_theme_stylebox_override("panel", panel_style)
	node_hud_layer.add_child(node_inspection_panel)
	node_inspection_text = Label.new()
	node_inspection_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_inspection_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node_inspection_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node_inspection_text.add_theme_font_size_override("font_size", 21)
	node_inspection_panel.add_child(node_inspection_text)
	node_inspection_panel.visible = false
	node_filter_rect = ColorRect.new()
	node_filter_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	node_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item;\nuniform sampler2D screen_texture : hint_screen_texture, filter_nearest;\nuniform bool enabled = true;\nvoid fragment(){ vec4 c = texture(screen_texture, SCREEN_UV); if(enabled){ c.rgb = floor(c.rgb * 31.0 + 0.5) / 31.0; float scan = 0.965 + 0.035 * sin(SCREEN_UV.y * 720.0 * 3.14159); c.rgb *= scan; } COLOR = c; }"
	var shader_material: ShaderMaterial = ShaderMaterial.new()
	shader_material.shader = shader
	node_filter_rect.material = shader_material
	node_hud_layer.add_child(node_filter_rect)
	node_filter_rect.z_index = 100
	node_fade_rect = ColorRect.new()
	node_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	node_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	node_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node_fade_rect.z_index = 110
	node_hud_layer.add_child(node_fade_rect)


func _build_camera() -> void:
	node_camera = Camera3D.new()
	node_camera.current = true
	node_camera.fov = 70.0
	add_child(node_camera)
	node_flashlight = SpotLight3D.new()
	node_flashlight.light_energy = 5.0
	node_flashlight.light_color = Color(1.0, 0.96, 0.88)
	node_flashlight.spot_range = 30.0
	node_flashlight.spot_angle = 32.0
	node_flashlight.shadow_enabled = true
	node_flashlight.visible = true
	node_camera.add_child(node_flashlight)
	node_camera_positions = [
		Vector3(14.0, 10.0, 15.0),
		Vector3(5.0, 5.0, 3.0),
		Vector3(FBI_X, 4.0, 5.8),
		Vector3(FBI_X, 2.7, -1.0)
	]
	node_camera_targets = [
		Vector3(0.0, 1.4, GROUP_Z),
		Vector3(0.0, 1.6, GROUP_Z),
		Vector3(FBI_X, 2.0, -6.8),
		Vector3(FBI_X, 2.6, -6.8)
	]
	_apply_view(0)


func _apply_view(index: int) -> void:
	node_view_index = index % node_camera_positions.size()
	node_act = 1 if node_view_index >= 2 else 0
	node_camera.global_position = node_camera_positions[node_view_index]
	node_camera.look_at(node_camera_targets[node_view_index], Vector3.UP)


func _build_timeline() -> void:
	var times: Array[float] = [0.0, 1.5, 3.5, 5.5, 7.5, 9.5, 11.0, 12.5, 14.0, 15.5]
	var actions: Array[Callable] = [
		_timeline_system,
		_timeline_arrival,
		_timeline_status,
		_timeline_radio,
		_timeline_johnny,
		_timeline_butch,
		_timeline_luka_laugh,
		_timeline_luka_shout,
		_timeline_confirmed,
		_timeline_transition
	]
	for i: int in range(times.size()):
		var event: TimelineEvent = TimelineEvent.new()
		event.time = times[i]
		event.action = actions[i]
		node_timeline.append(event)


func _timeline_system() -> void:
	node_system_label.text = "[СИСТЕМА]: Вызов полиции и медиков (/callw) уже оформлен по всем правилам."
	node_system_label.visible = true
	_add_chat("[СИСТЕМА]", "Вызов полиции и медиков (/callw) уже оформлен по всем правилам.")


func _timeline_arrival() -> void:
	node_luka.is_walking = true
	node_luka.walk_progress = 0.0
	_add_chat(
		"[СИСТЕМА]", "Luka Stryker прибыл после IC-звонка друга; в погоне и ДТП не участвовал."
	)


func _timeline_status() -> void:
	node_ic_label.text = "[IC-ДИАЛОГ]: Компания стоит в ожидании полиции и медиков, пострадавший не реагирует, друзья общаются между собой."
	node_ic_label.visible = true
	_add_chat(
		"[IC-ДИАЛОГ]",
		"Компания стоит в ожидании полиции и медиков, пострадавший не реагирует, друзья общаются между собой."
	)


func _timeline_radio() -> void:
	node_radio_label.text = "[RADIO]: Говорит какая-то Ида КОЧ..."
	node_radio_label.visible = true
	_add_chat("[RADIO]", "Говорит какая-то Ида КОЧ...")


func _timeline_johnny() -> void:
	_show_character_chat(
		node_johnny, "Что за бред у меня в телефоне играет? Какая-то Ида КОЧ.", 38, Color.WHITE
	)
	_add_chat("Johnny Caldwell", "Что за бред у меня в телефоне играет? Какая-то Ида КОЧ.")


func _timeline_butch() -> void:
	_show_character_chat(node_butch, "КОЧ.", 48, Color.WHITE)
	_add_chat("Butch Callaghan", "КОЧ.")


func _timeline_luka_laugh() -> void:
	_show_character_chat(node_luka, "Хахахзаха", 48, Color(1.0, 0.9, 0.5))
	_add_chat("Luka Stryker", "Хахахзаха")


func _timeline_luka_shout() -> void:
	_show_character_chat(node_luka, "КОЧЧЧЧЧЧ!", 92, Color(1.0, 0.35, 0.25))
	node_shout_time = 2.0
	_add_chat("Luka Stryker", "КОЧЧЧЧЧЧ!")


func _timeline_confirmed() -> void:
	node_air_label.text = "ХРОНОЛОГИЯ ПОДТВЕРЖДЕНА. ПЕРЕДАЧА ДЕЛА В ОТДЕЛ ФБР..."
	node_air_label.visible = true
	_add_chat("[СИСТЕМА]", "ХРОНОЛОГИЯ ПОДТВЕРЖДЕНА. ПЕРЕДАЧА ДЕЛА В ОТДЕЛ ФБР...")


func _timeline_transition() -> void:
	if node_fade_tween != null and node_fade_tween.is_valid():
		node_fade_tween.kill()
	node_fade_tween = create_tween()
	node_fade_tween.tween_property(node_fade_rect, "color:a", 1.0, 0.7)
	node_fade_tween.tween_callback(_enter_fbi)
	node_fade_tween.tween_property(node_fade_rect, "color:a", 0.0, 0.7)


func _enter_fbi() -> void:
	_apply_view(2)
	_add_chat("[FBI]", "Брифинг-зал. Дело #2026-KOCH открыто для разбора.")


func _show_character_chat(rig: CharacterRig, text: String, size: int, color: Color) -> void:
	rig.node_chat_label.text = text
	rig.node_chat_label.font_size = size
	rig.node_chat_label.modulate = color
	rig.node_chat_label.visible = true


func _add_chat(speaker: String, text: String) -> void:
	node_chat_log.append_text("[color=#78b8ff]" + speaker + "[/color]: " + text + "\n")


func _restart_timeline() -> void:
	if node_fade_tween != null and node_fade_tween.is_valid():
		node_fade_tween.kill()
	node_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	node_scene_time = 0.0
	node_chat_log.clear()
	for event: TimelineEvent in node_timeline:
		event.fired = false
	node_luka.position = node_luka.home_position
	node_luka.is_walking = false
	node_luka.walk_progress = 0.0
	node_system_label.visible = false
	node_ic_label.visible = false
	node_radio_label.visible = false
	node_air_label.visible = false
	node_inspection_panel.visible = false
	node_inspected_index = -1
	for rig: CharacterRig in [
		node_johnny, node_butch, node_steve, node_fletcher, node_luka, node_victim
	]:
		rig.node_chat_label.visible = false
	_apply_view(0)


func _process(delta: float) -> void:
	node_scene_time += delta
	node_blink_time += delta
	if node_blink_time >= 0.5:
		node_blink_time = 0.0
		node_hud_star_on = not node_hud_star_on
	for event: TimelineEvent in node_timeline:
		if not event.fired and node_scene_time >= event.time:
			event.fired = true
			event.action.call()
	_update_walk(delta)
	_update_camera(delta)
	_update_hud()
	_update_evidence_prompt()
	if node_shout_time > 0.0:
		node_shout_time -= delta
		var jitter: Vector3 = Vector3(
			node_rng.randf_range(-0.04, 0.04), node_rng.randf_range(-0.04, 0.04), 0.0
		)
		node_luka.node_chat_label.position = Vector3(0.0, 3.0, 0.0) + jitter
	if node_act == 1:
		for i: int in range(node_fbi_panel_mats.size()):
			var dist: float = node_camera.global_position.distance_to(node_fbi_panel_positions[i])
			node_fbi_panel_mats[i].emission_energy_multiplier = 2.2 if dist < 5.0 else 1.2


func _update_walk(delta: float) -> void:
	if not node_luka.is_walking:
		return
	node_luka.walk_progress += delta / WALK_DURATION
	var t: float = clampf(node_luka.walk_progress, 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	node_luka.position = node_luka.home_position.lerp(node_luka.walk_target, eased)
	var phase: float = node_scene_time * 8.0
	node_luka.node_left_leg.rotation.x = sin(phase) * 0.45
	node_luka.node_right_leg.rotation.x = -sin(phase) * 0.45
	if t >= 1.0:
		node_luka.is_walking = false
		node_luka.node_left_leg.rotation.x = 0.0
		node_luka.node_right_leg.rotation.x = 0.0


func _update_hud() -> void:
	var star: String = "★" if node_hud_star_on else "☆"
	var light_status: String = "ВКЛ" if node_flashlight_enabled else "ВЫКЛ"
	node_hud_label.text = "$00000228\n" + star + "\n20:21\n[ФОНАРИК: " + light_status + "]"


func _update_evidence_prompt() -> void:
	var nearest: int = -1
	var nearest_distance: float = 5.5
	for i: int in range(node_evidence.size()):
		var distance: float = node_camera.global_position.distance_to(
			node_evidence[i].global_position
		)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = i
	node_inspected_index = nearest
	node_prompt_label.text = "[E] Осмотреть улику" if nearest >= 0 else ""


func _update_camera(delta: float) -> void:
	var movement: Vector3 = Vector3.ZERO
	var speed: float = 7.0 if not Input.is_key_pressed(KEY_SHIFT) else 20.0
	var basis: Basis = node_camera.global_transform.basis
	if Input.is_physical_key_pressed(KEY_W):
		movement -= basis.z
	if Input.is_physical_key_pressed(KEY_S):
		movement += basis.z
	if Input.is_physical_key_pressed(KEY_A):
		movement -= basis.x
	if Input.is_physical_key_pressed(KEY_D):
		movement += basis.x
	if Input.is_physical_key_pressed(KEY_SPACE):
		movement += Vector3.UP
	if Input.is_physical_key_pressed(KEY_CTRL):
		movement -= Vector3.UP
	if movement.length_squared() > 0.0:
		node_camera.global_position += movement.normalized() * speed * delta


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT:
			node_mouse_held = mouse_button.pressed
			Input.mouse_mode = (
				Input.MOUSE_MODE_CAPTURED if node_mouse_held else Input.MOUSE_MODE_VISIBLE
			)
	elif event is InputEventMouseMotion and node_mouse_held:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		node_camera.rotation.y -= motion.relative.x * 0.0028
		node_camera.rotation.x = clampf(
			node_camera.rotation.x - motion.relative.y * 0.0028, -1.5, 1.5
		)
	elif event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			match key_event.physical_keycode:
				KEY_R:
					_restart_timeline()
				KEY_TAB:
					_apply_view(node_view_index + 1)
				KEY_F:
					_apply_view(2 if node_act == 0 else 0)
				KEY_L:
					node_flashlight_enabled = not node_flashlight_enabled
					node_flashlight.visible = node_flashlight_enabled
				KEY_V:
					node_filter_enabled = not node_filter_enabled
					var shader_material: ShaderMaterial = (
						node_filter_rect.material as ShaderMaterial
					)
					shader_material.set_shader_parameter("enabled", node_filter_enabled)
				KEY_E:
					_inspect_evidence()
				KEY_H:
					_show_verdict()
				KEY_ESCAPE:
					node_inspection_panel.visible = false
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _inspect_evidence() -> void:
	if node_inspected_index >= 0 and node_inspected_index < node_evidence_texts.size():
		node_inspection_text.text = node_evidence_texts[node_inspected_index]
		node_inspection_panel.visible = true
		_add_chat("[УЛИКА]", node_evidence_titles[node_inspected_index] + " осмотрена.")


func _show_verdict() -> void:
	node_inspection_text.text = "ВЕРДИКТ: По представленным материалам нарушение п. 2.1 не установлено. События /callw, IC-повод и контекст радиодиалога подтверждены таймлайном."
	node_inspection_panel.visible = true
	_add_chat("[FBI]", "Вердикт по делу #2026-KOCH открыт.")


func helper_mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func helper_emissive_mat(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = helper_mat(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func helper_box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> CSGBox3D:
	var box: CSGBox3D = CSGBox3D.new()
	box.size = size
	box.position = pos
	box.material = material
	parent.add_child(box)
	return box


func helper_box_mesh(
	parent: Node3D, size: Vector3, pos: Vector3, material: Material
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func helper_cylinder(
	parent: Node3D, radius: float, height: float, pos: Vector3, material: Material
) -> CSGCylinder3D:
	var cylinder: CSGCylinder3D = CSGCylinder3D.new()
	cylinder.radius = radius
	cylinder.height = height
	cylinder.position = pos
	cylinder.material = material
	parent.add_child(cylinder)
	return cylinder


func helper_sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> CSGSphere3D:
	var sphere: CSGSphere3D = CSGSphere3D.new()
	sphere.radius = radius
	sphere.position = pos
	sphere.radial_segments = 20
	sphere.rings = 12
	sphere.material = material
	parent.add_child(sphere)
	return sphere


func helper_capsule(
	parent: Node3D, radius: float, height: float, pos: Vector3, material: Material
) -> MeshInstance3D:
	var capsule_mesh: CapsuleMesh = CapsuleMesh.new()
	capsule_mesh.radius = radius
	capsule_mesh.height = height
	capsule_mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = capsule_mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func helper_limb(
	parent: Node3D, pivot_pos: Vector3, radius: float, length: float, material: Material
) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = pivot_pos
	parent.add_child(pivot)
	helper_capsule(pivot, radius, length, Vector3(0.0, -length * 0.5, 0.0), material)
	return pivot


func helper_quad(parent: Node3D, size: Vector2, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func helper_label3d(
	parent: Node3D, text: String, font_size: int, color: Color, pos: Vector3, width: float
) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = font_size
	label.modulate = color
	label.pixel_size = 0.004
	label.outline_size = 7
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = width
	label.position = pos
	parent.add_child(label)
	return label

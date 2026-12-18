extends Node3D
## Двухактная интерактивная 3D-реконструкция (Godot 4.7.2, строгая статическая типизация).
##
## АКТ 1 (0.0 - 15.0 c): ночная улица Лос-Анджелеса - точная реконструкция
## инцидента по секундам, синяя сфера слышимости SAMP (15 м), ракурс Admin POV.
## АКТ 2 (с 15.5 c): плавный переход (fade-out / fade-in через ColorRect)
## в брифинг-зал отдела ФБР, где те же участники в костюмах разбирают
## официальный Кейс-файл на большом проекционном экране.
##
## Хронология Акта 1 (перезапуск клавишей R):
##   0.0 c  - системная отметка о вызове служб (/callw);
##   1.5 c  - Luka Stryker подходит со стороны с 14 метров;
##   3.5 c  - статус IC-диалога компании;
##   5.5 c  - радиоэфир над телефоном Johnny Caldwell;
##   7.5 c  - реплика Johnny Caldwell;
##   9.5 c  - реплика Butch Callaghan;
##  11.0 c  - смех Luka Stryker;
##  12.5 c  - крик «КОЧЧЧЧЧЧ!» крупным шрифтом с лёгкой тряской текста;
##  14.0 c  - надпись «ХРОНОЛОГИЯ ПОДТВЕРЖДЕНА...» в воздухе над улицей;
##  15.5 c  - fade-out / fade-in, камера переезжает в брифинг-зал ФБР.
##
## Управление: WASD + зажатая ПКМ - полёт, Shift - ускорение,
## Space / Ctrl - вверх / вниз, Tab - 5 фиксированных точек,
## F - мгновенный телепорт между Улицей ЛА и Отделом ФБР,
## R - повтор сцены, L - фонарик камеры, H - секретный режим «Глаза Правды».

# ---------------------------------------------------------------------------
# Константы раскладки уровня (метры)
# ---------------------------------------------------------------------------
const ROAD_LENGTH: float = 90.0
const ROAD_WIDTH: float = 8.0
const SIDEWALK_WIDTH: float = 4.0
const SIDEWALK_HEIGHT: float = 0.15
const CURB_HEIGHT: float = 0.22
const GROUP_Z: float = -6.0
const LUKA_START_X: float = 14.0
const LUKA_END_X: float = -0.6
const WALK_DURATION: float = 4.5
const SAMP_RADIUS: float = 15.0
const FBI_X: float = 200.0
const SAFE_DISTANCE: float = 3.0
const VIEW_COUNT: int = 5


# ---------------------------------------------------------------------------
# Вспомогательные классы
# ---------------------------------------------------------------------------
class TimelineEvent:
	var time: float = 0.0
	var action: Callable
	var fired: bool = false


class CharacterRig:
	extends Node3D
	var display_name: String = ""
	var body_root: Node3D
	var left_leg: Node3D
	var right_leg: Node3D
	var left_arm: Node3D
	var right_arm: Node3D
	var name_label: Label3D
	var chat_label: Label3D
	var chat_base_pos: Vector3 = Vector3.ZERO
	var home_position: Vector3 = Vector3.ZERO
	var walk_target: Vector3 = Vector3.ZERO
	var walk_facing_yaw: float = 0.0
	var is_walking: bool = false
	var walk_progress: float = 0.0


# ---------------------------------------------------------------------------
# Состояние сцены
# ---------------------------------------------------------------------------
var _camera: Camera3D
var _scene_time: float = 0.0
var _timeline: Array[TimelineEvent] = []
var _location: int = 0
# Участники Акта 1 (улица).
var _johnny: CharacterRig
var _butch: CharacterRig
var _steve: CharacterRig
var _fletcher: CharacterRig
var _luka: CharacterRig
var _erling: CharacterRig
# Участники Акта 2 (брифинг-зал ФБР).
var _fbi_rigs: Array[CharacterRig] = []
# Подписи улицы.
var _system_label: Label3D
var _ic_label: Label3D
var _radio_label: Label3D
var _air_label: Label3D
# Визуализации Акта 1.
var _sphere: MeshInstance3D
var _sphere_label: Label3D
# Интерфейс.
var _fade_rect: ColorRect
var _aimbot_label: Label
var _view_label: Label
var _view_label_timer: float = 0.0
var _aimbot_timer: float = 0.0
var _aimbot_cooldown: float = 0.0
# Фонарик камеры и плашка режима «Глаза Правды».
var _flashlight: SpotLight3D
var _truth_panel: PanelContainer
var _truth_timer: float = 0.0
# Ракурсы.
var _view_index: int = 0
var _view_positions: Array[Vector3] = []
var _view_targets: Array[Vector3] = []
var _view_names: Array[String] = []
# Сейф ФБР (пасхалка).
var _safe_pos: Vector3 = Vector3.ZERO
var _fbi_panel_mats: Array[StandardMaterial3D] = []
var _fbi_panel_positions: Array[Vector3] = []
# Твины и ввод.
var _cam_tween: Tween
var _luka_turn_tween: Tween
var _act_tween: Tween
var _radio_tween: Tween
var _air_tween: Tween
var _misc_tweens: Array[Tween] = []
var _rig_chat_tweens: Dictionary[CharacterRig, Tween] = {}
var _shout_active: bool = false
var _shout_timer: float = 0.0
var _rmb_held: bool = false
var _light_pool_texture: Texture2D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# ---------------------------------------------------------------------------
# Инициализация
# ---------------------------------------------------------------------------
func _ready() -> void:
	_rng.seed = 1337
	_light_pool_texture = _make_radial_texture(128)
	_build_environment()
	_build_street()
	_build_buildings()
	_build_street_lamps()
	_build_motorcycle()
	_build_characters()
	_build_boombox()
	_build_sound_sphere()
	_build_fbi_room()
	_build_ui()
	_build_camera()
	_build_timeline()
	_restart_timeline()


# ---------------------------------------------------------------------------
# Окружение: ночное небо, дымка, Glow
# ---------------------------------------------------------------------------
func _build_environment() -> void:
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.025, 0.07)
	sky_mat.sky_horizon_color = Color(0.09, 0.07, 0.13)
	sky_mat.sky_curve = 0.12
	sky_mat.sky_energy_multiplier = 0.7
	sky_mat.ground_bottom_color = Color(0.005, 0.005, 0.012)
	sky_mat.ground_horizon_color = Color(0.07, 0.055, 0.09)
	sky_mat.ground_curve = 0.08
	sky_mat.ground_energy_multiplier = 0.5
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.06
	sky.sky_material = sky_mat
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.15
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 1.0
	env.glow_hdr_luminance_cap = 12.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.09, 0.14)
	env.fog_light_energy = 0.6
	env.fog_sun_scatter = 0.0
	env.fog_density = 0.012
	env.fog_sky_affect = 0.35
	env.fog_height = 1.5
	env.fog_height_density = 0.02
	env.fog_depth_curve = 1.0
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 85.0
	env.volumetric_fog_enabled = false
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-52.0, -30.0, 0.0)
	add_child(moon)


# ---------------------------------------------------------------------------
# Улица: асфальт, разметка, бордюры, тротуары
# ---------------------------------------------------------------------------
func _build_street() -> void:
	var asphalt: StandardMaterial3D = _mat(Color(0.055, 0.055, 0.06), 0.95)
	var sidewalk_mat: StandardMaterial3D = _mat(Color(0.16, 0.16, 0.17), 0.9)
	var curb_mat: StandardMaterial3D = _mat(Color(0.22, 0.22, 0.23), 0.85)
	var paint_mat: StandardMaterial3D = _mat(Color(0.75, 0.7, 0.25), 0.8)
	var white_paint: StandardMaterial3D = _mat(Color(0.8, 0.8, 0.82), 0.8)
	var ground_mat: StandardMaterial3D = _mat(Color(0.03, 0.03, 0.035), 1.0)
	_box(self, Vector3(ROAD_LENGTH + 40.0, 0.2, 60.0),
			Vector3(0.0, -0.11, 0.0), ground_mat)
	# Двухполосный асфальт.
	_box(self, Vector3(ROAD_LENGTH, 0.1, ROAD_WIDTH),
			Vector3(0.0, 0.0, 0.0), asphalt)
	# Тротуары с обеих сторон.
	var walk_z: float = ROAD_WIDTH * 0.5 + SIDEWALK_WIDTH * 0.5
	_box(self, Vector3(ROAD_LENGTH, SIDEWALK_HEIGHT, SIDEWALK_WIDTH),
			Vector3(0.0, SIDEWALK_HEIGHT * 0.5, walk_z), sidewalk_mat)
	_box(self, Vector3(ROAD_LENGTH, SIDEWALK_HEIGHT, SIDEWALK_WIDTH),
			Vector3(0.0, SIDEWALK_HEIGHT * 0.5, -walk_z), sidewalk_mat)
	# Бордюры.
	var curb_z: float = ROAD_WIDTH * 0.5 + 0.125
	_box(self, Vector3(ROAD_LENGTH, CURB_HEIGHT, 0.25),
			Vector3(0.0, CURB_HEIGHT * 0.5, curb_z), curb_mat)
	_box(self, Vector3(ROAD_LENGTH, CURB_HEIGHT, 0.25),
			Vector3(0.0, CURB_HEIGHT * 0.5, -curb_z), curb_mat)
	# Краевые линии разметки.
	_box(self, Vector3(ROAD_LENGTH, 0.02, 0.12),
			Vector3(0.0, 0.06, ROAD_WIDTH * 0.5 - 0.35), white_paint)
	_box(self, Vector3(ROAD_LENGTH, 0.02, 0.12),
			Vector3(0.0, 0.06, -(ROAD_WIDTH * 0.5 - 0.35)), white_paint)
	# Центральная прерывистая жёлтая разметка.
	var dash_count: int = 22
	var dash_step: float = (ROAD_LENGTH - 4.0) / float(dash_count - 1)
	for i in range(dash_count):
		var x: float = -ROAD_LENGTH * 0.5 + 2.0 + float(i) * dash_step
		_box(self, Vector3(2.2, 0.02, 0.14), Vector3(x, 0.06, 0.0), paint_mat)


# ---------------------------------------------------------------------------
# Здания: CSGCombiner3D с вырезами окон и дверей (SUBTRACTION)
# ---------------------------------------------------------------------------
func _build_buildings() -> void:
	# Северная сторона (за спинами группы).
	_make_building(Vector3(-14.0, 0.0, -11.0), Vector3(16.0, 9.0, 6.0),
			Color(0.23, 0.19, 0.17), true, false)
	_make_building(Vector3(4.0, 0.0, -11.0), Vector3(16.0, 12.0, 6.0),
			Color(0.2, 0.17, 0.15), false, true)
	_make_building(Vector3(20.0, 0.0, -11.0), Vector3(12.0, 7.0, 6.0),
			Color(0.18, 0.18, 0.22), false, false)
	_make_building(Vector3(-30.0, 0.0, -11.0), Vector3(12.0, 10.0, 6.0),
			Color(0.16, 0.17, 0.2), false, false)
	# Южная сторона.
	_make_building(Vector3(-18.0, 0.0, 11.0), Vector3(18.0, 11.0, 6.0),
			Color(0.19, 0.17, 0.15), true, false)
	_make_building(Vector3(2.0, 0.0, 11.0), Vector3(16.0, 8.0, 6.0),
			Color(0.17, 0.18, 0.21), true, false)
	_make_building(Vector3(22.0, 0.0, 11.0), Vector3(14.0, 13.0, 6.0),
			Color(0.21, 0.18, 0.16), false, false)
	_make_building(Vector3(-34.0, 0.0, 11.0), Vector3(12.0, 9.0, 6.0),
			Color(0.15, 0.16, 0.19), false, false)


func _make_building(center: Vector3, size: Vector3, color: Color,
		with_door: bool, skip_ground_floor: bool) -> void:
	var combiner: CSGCombiner3D = CSGCombiner3D.new()
	combiner.position = center + Vector3(0.0, size.y * 0.5, 0.0)
	add_child(combiner)
	var wall_mat: StandardMaterial3D = _mat(color, 0.92)
	_box(combiner, size, Vector3.ZERO, wall_mat)
	# Направление фасада к улице: северные здания смотрят в +Z, южные - в -Z.
	var facing: float = 1.0 if center.z < 0.0 else -1.0
	var cols: int = int(size.x / 3.0)
	var rows: int = int(size.y / 2.6)
	for cx in range(cols):
		for ry in range(rows):
			if skip_ground_floor and ry == 0:
				continue
			var wx: float = -size.x * 0.5 + (float(cx) + 0.5) * (size.x / float(cols))
			var wy: float = -size.y * 0.5 + 1.6 + float(ry) * 2.4
			if wy > size.y * 0.5 - 0.8:
				continue
			if with_door and ry == 0 and absf(wx) < 1.2:
				continue
			# Вырез окна: пробивает фасад, но оставляет заднюю стенку ниши.
			var cut_size: Vector3 = Vector3(1.4, 1.5, size.z - 0.3)
			var cut_pos: Vector3 = Vector3(wx, wy, facing * 0.3)
			_box(combiner, cut_size, cut_pos, wall_mat,
					CSGShape3D.OPERATION_SUBTRACTION)
			# Светящаяся (или тёмная) вставка в глубине ниши.
			var win_mat: StandardMaterial3D
			if _rng.randf() < 0.45:
				var warm: bool = _rng.randf() < 0.7
				var glow_color: Color = Color(1.0, 0.75, 0.4) if warm \
						else Color(0.6, 0.75, 1.0)
				win_mat = _emissive_mat(glow_color, 1.6)
			else:
				win_mat = _mat(Color(0.03, 0.04, 0.07), 0.4, 0.6)
			var inset_pos: Vector3 = Vector3(
					wx, wy, -facing * (size.z * 0.5 - 0.5))
			var inset: MeshInstance3D = _quad(
					combiner, Vector2(1.3, 1.4), inset_pos, win_mat)
			inset.rotation.y = 0.0 if facing > 0.0 else PI
	if with_door:
		# Вырез дверного проёма и светящаяся вставка за ним.
		var door_cut: Vector3 = Vector3(1.6, 2.6, size.z - 0.2)
		var door_pos: Vector3 = Vector3(
				0.0, -size.y * 0.5 + 1.3, facing * 0.2)
		_box(combiner, door_cut, door_pos, wall_mat,
				CSGShape3D.OPERATION_SUBTRACTION)
		var door_inset_pos: Vector3 = Vector3(
				0.0, -size.y * 0.5 + 1.25, -facing * (size.z * 0.5 - 0.35))
		var door_quad: MeshInstance3D = _quad(combiner, Vector2(1.5, 2.5),
				door_inset_pos, _emissive_mat(Color(0.9, 0.6, 0.25), 0.8))
		door_quad.rotation.y = 0.0 if facing > 0.0 else PI


# ---------------------------------------------------------------------------
# Уличные фонари с тёплым оранжевым светом
# ---------------------------------------------------------------------------
func _build_street_lamps() -> void:
	var lamp_xs: Array[float] = [-12.0, 0.0, 12.0]
	for x in lamp_xs:
		_make_lamp(Vector3(x, SIDEWALK_HEIGHT, 5.2))


func _make_lamp(pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	add_child(root)
	var metal: StandardMaterial3D = _mat(Color(0.08, 0.08, 0.09), 0.6, 0.7)
	_cylinder(root, 0.16, 0.5, Vector3(0.0, 0.25, 0.0), metal)
	_cylinder(root, 0.07, 5.2, Vector3(0.0, 2.6, 0.0), metal)
	_box(root, Vector3(0.08, 0.08, 1.6), Vector3(0.0, 5.1, -0.75), metal)
	_box(root, Vector3(0.34, 0.12, 0.5), Vector3(0.0, 5.05, -1.5), metal)
	_sphere(root, 0.11, Vector3(0.0, 4.95, -1.5),
			_emissive_mat(Color(1.0, 0.62, 0.28), 3.0))
	var omni: OmniLight3D = OmniLight3D.new()
	omni.light_color = Color(1.0, 0.58, 0.24)
	omni.light_energy = 2.2
	omni.omni_range = 14.0
	omni.omni_attenuation = 1.2
	omni.position = Vector3(0.0, 4.9, -1.5)
	root.add_child(omni)
	# Мягкое пятно света на земле под фонарём.
	var pool_mat: StandardMaterial3D = StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pool_mat.albedo_texture = _light_pool_texture
	pool_mat.albedo_color = Color(1.0, 0.6, 0.25, 0.35)
	var pool_mesh: PlaneMesh = PlaneMesh.new()
	pool_mesh.orientation = PlaneMesh.FACE_Y
	pool_mesh.size = Vector2(7.0, 7.0)
	var pool: MeshInstance3D = MeshInstance3D.new()
	pool.mesh = pool_mesh
	pool.material_override = pool_mat
	pool.position = Vector3(0.0, 0.09, -1.5)
	root.add_child(pool)


# ---------------------------------------------------------------------------
# Упавший мотоцикл и пострадавший в стадии ДТП
# ---------------------------------------------------------------------------
func _build_motorcycle() -> void:
	var bike: Node3D = Node3D.new()
	bike.position = Vector3(2.0, 0.05, -3.1)
	bike.rotation.y = deg_to_rad(-25.0)
	add_child(bike)
	var frame_mat: StandardMaterial3D = _mat(Color(0.55, 0.08, 0.08), 0.35, 0.6)
	var dark_mat: StandardMaterial3D = _mat(Color(0.05, 0.05, 0.06), 0.5, 0.4)
	var chrome_mat: StandardMaterial3D = _mat(Color(0.7, 0.72, 0.75), 0.25, 0.9)
	var tire_mat: StandardMaterial3D = _mat(Color(0.02, 0.02, 0.02), 0.95)
	# Колёса лежат плашмя: мотоцикл упал на бок.
	_cylinder(bike, 0.33, 0.12, Vector3(-0.75, 0.06, 0.0), tire_mat)
	_cylinder(bike, 0.33, 0.12, Vector3(0.75, 0.06, 0.0), tire_mat)
	_cylinder(bike, 0.13, 0.14, Vector3(-0.75, 0.06, 0.0), chrome_mat)
	_cylinder(bike, 0.13, 0.14, Vector3(0.75, 0.06, 0.0), chrome_mat)
	# Рама, бак, сиденье, двигатель.
	_box(bike, Vector3(1.15, 0.14, 0.2), Vector3(0.0, 0.16, 0.0), frame_mat)
	_box(bike, Vector3(0.45, 0.16, 0.3), Vector3(0.18, 0.24, 0.0), frame_mat)
	_box(bike, Vector3(0.5, 0.08, 0.26), Vector3(-0.38, 0.22, 0.0), dark_mat)
	_box(bike, Vector3(0.35, 0.2, 0.26), Vector3(0.05, 0.14, 0.0), dark_mat)
	# Вилка и руль.
	var fork: CSGCylinder3D = _cylinder(
			bike, 0.035, 0.6, Vector3(0.7, 0.2, 0.0), chrome_mat)
	fork.rotation_degrees.z = 70.0
	var bar: CSGCylinder3D = _cylinder(
			bike, 0.03, 0.55, Vector3(0.62, 0.3, 0.0), chrome_mat)
	bar.rotation_degrees.x = 90.0
	# Выхлопная труба и фара.
	var exhaust: CSGCylinder3D = _cylinder(
			bike, 0.06, 0.85, Vector3(-0.05, 0.1, 0.16), chrome_mat)
	exhaust.rotation_degrees.z = 90.0
	_sphere(bike, 0.09, Vector3(0.55, 0.28, 0.0),
			_emissive_mat(Color(0.9, 0.85, 0.6), 0.6))
	# Масляное пятно под мотоциклом и упавший шлем.
	_cylinder(self, 0.5, 0.01, Vector3(2.0, 0.055, -3.1),
			_mat(Color(0.01, 0.01, 0.01), 0.3))
	var helmet: CSGSphere3D = _sphere(self, 0.16, Vector3(2.7, 0.18, -3.6),
			_mat(Color(0.1, 0.1, 0.12), 0.3, 0.5))
	helmet.scale = Vector3(1.0, 0.8, 1.0)


# ---------------------------------------------------------------------------
# Персонажи Акта 1: компания, Luka Stryker, пострадавший
# ---------------------------------------------------------------------------
func _build_characters() -> void:
	_johnny = _make_character("Johnny Caldwell",
			Vector3(-1.6, SIDEWALK_HEIGHT, GROUP_Z),
			Color(0.85, 0.6, 0.45), Color(0.15, 0.35, 0.75),
			Color(0.1, 0.1, 0.12), Color(0.85, 0.2, 0.2),
			true, false, Color.BLACK, PI)
	_butch = _make_character("Butch Callaghan",
			Vector3(0.4, SIDEWALK_HEIGHT, GROUP_Z - 0.3),
			Color(0.75, 0.5, 0.35), Color(0.2, 0.55, 0.25),
			Color(0.25, 0.2, 0.15), Color(0.1, 0.1, 0.1),
			true, false, Color.BLACK, PI)
	_steve = _make_character("Steve Bins",
			Vector3(2.4, SIDEWALK_HEIGHT, GROUP_Z),
			Color(0.6, 0.4, 0.3), Color(0.7, 0.7, 0.72),
			Color(0.3, 0.3, 0.35), Color(0.2, 0.4, 0.8),
			true, false, Color.BLACK, PI)
	_fletcher = _make_character("Fletcher Cormier",
			Vector3(0.6, SIDEWALK_HEIGHT, GROUP_Z + 0.9),
			Color(0.9, 0.75, 0.6), Color(0.55, 0.2, 0.5),
			Color(0.15, 0.15, 0.2), Color(0.9, 0.8, 0.2),
			true, false, Color.BLACK, PI)
	# Luka Stryker стартует в 14 метрах по тротуару (прибыл после звонка).
	_luka = _make_character("Luka Stryker",
			Vector3(LUKA_START_X, SIDEWALK_HEIGHT, GROUP_Z),
			Color(0.8, 0.55, 0.4), Color(0.85, 0.5, 0.1),
			Color(0.12, 0.12, 0.14), Color(0.1, 0.1, 0.1),
			true, false, Color.BLACK, PI * 0.5)
	_luka.walk_target = Vector3(LUKA_END_X, SIDEWALK_HEIGHT, GROUP_Z - 0.2)
	_luka.walk_facing_yaw = PI * 0.5
	_luka.rotation.y = _luka.walk_facing_yaw
	# Телефон в руке Johnny Caldwell и подпись радиоэфира над ним.
	_box(_johnny.right_arm, Vector3(0.09, 0.16, 0.03),
			Vector3(0.0, -0.72, -0.05), _mat(Color(0.05, 0.05, 0.07), 0.4, 0.5))
	_radio_label = _make_label(_johnny, "", 44, Color(0.5, 1.0, 0.6),
			Vector3(0.45, 1.7, -0.3), 1000.0)
	_radio_label.visible = false
	# Пострадавший лежит на боку возле мотоцикла (стадия после наезда).
	_erling = _make_character("Erling Aasgaard",
			Vector3(2.9, 0.22, -2.5),
			Color(0.7, 0.5, 0.35), Color(0.3, 0.3, 0.32),
			Color(0.2, 0.2, 0.22), Color(0.6, 0.1, 0.1),
			true, false, Color.BLACK, -35.0)
	_erling.rotation_degrees = Vector3(0.0, -35.0, 90.0)
	var inv_basis: Basis = _erling.transform.basis.inverse()
	_erling.name_label.position = inv_basis * Vector3(0.0, 0.55, 0.0)
	_erling.chat_label.position = inv_basis * Vector3(0.0, 0.95, 0.0)
	_erling.chat_base_pos = _erling.chat_label.position
	# Тёмное пятно под пострадавшим.
	_cylinder(self, 0.45, 0.01, Vector3(2.9, 0.055, -2.5),
			_mat(Color(0.25, 0.02, 0.02), 0.4))
	# Системная отметка и статус IC-диалога над компанией.
	_system_label = _make_label(self, "", 40, Color(0.4, 1.0, 0.5),
			Vector3(0.0, 5.6, GROUP_Z), 900.0)
	_system_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Исходный факт присутствует с 0.0 секунды - ещё до приезда Луки.
	_system_label.text = "[СИСТЕМА]: Вызов полиции и медиков (/callw) "
	_system_label.text += "уже оформлен по всем правилам."
	_system_label.visible = true
	_ic_label = _make_label(self, "", 36, Color(0.5, 0.9, 1.0),
			Vector3(0.0, 4.95, GROUP_Z), 950.0)
	_ic_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_ic_label.visible = false
	# Надпись в воздухе над улицей о передаче дела в ФБР.
	_air_label = _make_label(self, "", 80, Color(1.0, 0.6, 0.2),
			Vector3(0.0, 10.0, -8.0), 2200.0)
	_air_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_air_label.visible = false
	_air_label.modulate.a = 0.0


func _make_character(char_name: String, pos: Vector3, skin: Color,
		shirt: Color, pants: Color, cap: Color, wear_cap: bool,
		with_tie: bool, tie_color: Color, yaw: float) -> CharacterRig:
	var rig: CharacterRig = CharacterRig.new()
	rig.display_name = char_name
	rig.position = pos
	rig.home_position = pos
	rig.rotation.y = yaw
	add_child(rig)
	var skin_mat: StandardMaterial3D = _mat(skin, 0.7)
	var shirt_mat: StandardMaterial3D = _mat(shirt, 0.85)
	var pants_mat: StandardMaterial3D = _mat(pants, 0.9)
	var cap_mat: StandardMaterial3D = _mat(cap, 0.8)
	rig.body_root = Node3D.new()
	rig.add_child(rig.body_root)
	# Ноги на пивотах бёдер (для анимации ходьбы).
	rig.left_leg = _limb(rig.body_root, Vector3(-0.11, 0.95, 0.0),
			0.09, 0.95, pants_mat)
	rig.right_leg = _limb(rig.body_root, Vector3(0.11, 0.95, 0.0),
			0.09, 0.95, pants_mat)
	# Торс, руки на пивотах плеч, голова.
	_capsule(rig.body_root, 0.17, 0.8, Vector3(0.0, 1.32, 0.0), shirt_mat)
	rig.left_arm = _limb(rig.body_root, Vector3(-0.26, 1.6, 0.0),
			0.06, 0.72, shirt_mat)
	rig.right_arm = _limb(rig.body_root, Vector3(0.26, 1.6, 0.0),
			0.06, 0.72, shirt_mat)
	_sphere(rig.body_root, 0.14, Vector3(0.0, 1.9, 0.0), skin_mat)
	if wear_cap:
		var cap_top: CSGSphere3D = _sphere(
				rig.body_root, 0.15, Vector3(0.0, 1.97, 0.01), cap_mat)
		cap_top.scale = Vector3(1.0, 0.55, 1.0)
		_box(rig.body_root, Vector3(0.17, 0.03, 0.13),
				Vector3(0.0, 1.95, -0.15), cap_mat)
	if with_tie:
		_box(rig.body_root, Vector3(0.07, 0.3, 0.03),
				Vector3(0.0, 1.42, -0.155), _mat(tie_color, 0.6))
	# Имя над головой и отдельная подпись для реплики чата.
	rig.name_label = _make_label(rig, char_name, 56, Color.WHITE,
			Vector3(0.0, 2.35, 0.0), 700.0)
	rig.chat_label = _make_label(rig, "", 52, Color.WHITE,
			Vector3(0.0, 3.0, 0.0), 1000.0)
	rig.chat_label.visible = false
	rig.chat_base_pos = rig.chat_label.position
	return rig


# ---------------------------------------------------------------------------
# Сфера слышимости SAMP (радиус 15 м) вокруг группы
# ---------------------------------------------------------------------------
func _build_sound_sphere() -> void:
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = SAMP_RADIUS
	sphere_mesh.height = SAMP_RADIUS * 2.0
	sphere_mesh.radial_segments = 48
	sphere_mesh.rings = 24
	var sphere_mat: StandardMaterial3D = StandardMaterial3D.new()
	sphere_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sphere_mat.albedo_color = Color(0.2, 0.5, 1.0, 0.07)
	sphere_mat.emission_enabled = true
	sphere_mat.emission = Color(0.2, 0.5, 1.0)
	sphere_mat.emission_energy_multiplier = 0.35
	_sphere = MeshInstance3D.new()
	_sphere.mesh = sphere_mesh
	_sphere.material_override = sphere_mat
	_sphere.position = Vector3(0.0, 1.5, GROUP_Z)
	add_child(_sphere)
	_sphere_label = _make_label(self,
			"SAMP — радиус слышимости: 15 м", 60, Color(0.4, 0.7, 1.0),
			Vector3(0.0, SAMP_RADIUS + 1.7, GROUP_Z), 1200.0)
	_sphere_label.no_depth_test = true


# ---------------------------------------------------------------------------
# Пасхалка №1: переносная магнитола рядом с компанией на тротуаре
# ---------------------------------------------------------------------------
func _build_boombox() -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(-3.4, SIDEWALK_HEIGHT, GROUP_Z + 0.4)
	root.rotation.y = deg_to_rad(15.0)
	add_child(root)
	var body_mat: StandardMaterial3D = _mat(Color(0.12, 0.12, 0.14), 0.7)
	var speaker_mat: StandardMaterial3D = _mat(Color(0.05, 0.05, 0.06), 0.9)
	var trim_mat: StandardMaterial3D = _mat(Color(0.35, 0.35, 0.38), 0.5, 0.6)
	# Корпус магнитолы.
	_box(root, Vector3(0.72, 0.38, 0.26), Vector3(0.0, 0.19, 0.0), body_mat)
	# Два динамика-цилиндрика на лицевой панели.
	var speaker_xs: Array[float] = [-0.2, 0.2]
	for sx in speaker_xs:
		var speaker: CSGCylinder3D = _cylinder(
				root, 0.11, 0.05, Vector3(sx, 0.19, 0.14), speaker_mat)
		speaker.rotation_degrees.x = 90.0
	# Кассетное окно и кнопки.
	_box(root, Vector3(0.16, 0.1, 0.03),
			Vector3(0.0, 0.19, 0.135), _emissive_mat(Color(0.9, 0.7, 0.2), 0.8))
	_box(root, Vector3(0.3, 0.04, 0.08),
			Vector3(0.0, 0.4, 0.06), trim_mat)
	# Переносная ручка сверху.
	_box(root, Vector3(0.46, 0.05, 0.05),
			Vector3(0.0, 0.47, 0.0), trim_mat)
	# Ярко-жёлтый 3D-стикер над магнитолой.
	_make_label(root,
			"FM 104.8 — IDA KOCH LIVE | Лучше звоните Солу", 40,
			Color(1.0, 0.85, 0.05), Vector3(0.0, 0.85, 0.0), 1100.0)


# ---------------------------------------------------------------------------
# АКТ 2: брифинг-зал отдела ФБР (X = 200)
# ---------------------------------------------------------------------------
func _build_fbi_room() -> void:
	var carpet: StandardMaterial3D = _mat(Color(0.1, 0.1, 0.12), 1.0)
	var wall_mat: StandardMaterial3D = _mat(Color(0.14, 0.14, 0.16), 0.95)
	var ceiling_mat: StandardMaterial3D = _mat(Color(0.2, 0.2, 0.22), 0.95)
	# Ковровое покрытие пола.
	_box(self, Vector3(16.6, 0.2, 14.6),
			Vector3(FBI_X, -0.1, 0.0), carpet)
	# Стены (тёмно-серые).
	_box(self, Vector3(16.6, 4.8, 0.3),
			Vector3(FBI_X, 2.4, -7.0), wall_mat)
	_box(self, Vector3(16.6, 4.8, 0.3),
			Vector3(FBI_X, 2.4, 7.0), wall_mat)
	_box(self, Vector3(0.3, 4.8, 14.6),
			Vector3(FBI_X - 8.0, 2.4, 0.0), wall_mat)
	_box(self, Vector3(0.3, 4.8, 14.6),
			Vector3(FBI_X + 8.0, 2.4, 0.0), wall_mat)
	# Потолок и светильники (холодный офисный белый свет).
	_box(self, Vector3(16.6, 0.2, 14.6),
			Vector3(FBI_X, 4.9, 0.0), ceiling_mat)
	var fixture_mat: StandardMaterial3D = _emissive_mat(
			Color(0.85, 0.92, 1.0), 2.2)
	var light_xs: Array[float] = [FBI_X - 3.6, FBI_X + 3.6]
	var light_zs: Array[float] = [-3.2, 3.2]
	for lx in light_xs:
		for lz in light_zs:
			_box(self, Vector3(2.2, 0.08, 0.9),
					Vector3(lx, 4.75, lz), fixture_mat)
			var office_light: OmniLight3D = OmniLight3D.new()
			office_light.light_color = Color(0.85, 0.92, 1.0)
			office_light.light_energy = 1.6
			office_light.omni_range = 13.0
			office_light.omni_attenuation = 1.4
			office_light.position = Vector3(lx, 4.4, lz)
			office_light.shadow_enabled = true
			add_child(office_light)
	# Дверь на дальней стене.
	var door_mat: StandardMaterial3D = _mat(Color(0.28, 0.2, 0.12), 0.8)
	_box(self, Vector3(1.4, 2.6, 0.1),
			Vector3(FBI_X + 5.5, 1.3, 6.8), door_mat)
	# Длинный переговорный стол из тёмного дерева.
	var wood: StandardMaterial3D = _mat(Color(0.16, 0.09, 0.05), 0.55)
	_box(self, Vector3(2.0, 0.14, 6.4),
			Vector3(FBI_X, 0.75, 0.0), wood)
	_box(self, Vector3(0.4, 0.68, 1.6),
			Vector3(FBI_X, 0.34, -2.0), wood)
	_box(self, Vector3(0.4, 0.68, 1.6),
			Vector3(FBI_X, 0.34, 2.0), wood)
	# Стулья вокруг стола, улики на столе, экран и сейф.
	_build_fbi_characters()
	_build_table_evidence()
	_build_fbi_screen()
	_build_safe()


func _make_chair(pos: Vector3, back_side: float) -> void:
	var chair_mat: StandardMaterial3D = _mat(Color(0.1, 0.1, 0.11), 0.8)
	_box(self, Vector3(0.52, 0.06, 0.52),
			Vector3(pos.x, 0.45, pos.z), chair_mat)
	_box(self, Vector3(0.06, 0.6, 0.52),
			Vector3(pos.x + back_side * 0.26, 0.75, pos.z), chair_mat)
	var leg_offsets: Array[Vector2] = [
		Vector2(-0.21, -0.21), Vector2(0.21, -0.21),
		Vector2(-0.21, 0.21), Vector2(0.21, 0.21),
	]
	for off in leg_offsets:
		_box(self, Vector3(0.05, 0.42, 0.05),
				Vector3(pos.x + off.x, 0.21, pos.z + off.y), chair_mat)


func _build_fbi_characters() -> void:
	var names: Array[String] = [
		"Johnny Caldwell", "Butch Callaghan", "Steve Bins",
		"Fletcher Cormier", "Luka Stryker", "Erling Aasgaard",
	]
	var skins: Array[Color] = [
		Color(0.85, 0.6, 0.45), Color(0.75, 0.5, 0.35),
		Color(0.6, 0.4, 0.3), Color(0.9, 0.75, 0.6),
		Color(0.8, 0.55, 0.4), Color(0.7, 0.5, 0.35),
	]
	var tie_colors: Array[Color] = [
		Color(0.6, 0.1, 0.1), Color(0.15, 0.2, 0.5),
		Color(0.4, 0.4, 0.45), Color(0.5, 0.15, 0.4),
		Color(0.7, 0.4, 0.1), Color(0.2, 0.35, 0.2),
	]
	# Три агента/свидетеля с каждой стороны стола, все смотрят на экран.
	var positions: Array[Vector3] = [
		Vector3(FBI_X - 2.1, 0.0, -2.0),
		Vector3(FBI_X - 2.1, 0.0, 0.0),
		Vector3(FBI_X - 2.1, 0.0, 2.0),
		Vector3(FBI_X + 2.1, 0.0, -2.0),
		Vector3(FBI_X + 2.1, 0.0, 0.0),
		Vector3(FBI_X + 2.1, 0.0, 2.0),
	]
	var suit_shirt: Color = Color(0.92, 0.92, 0.94)
	var suit_pants: Color = Color(0.04, 0.04, 0.05)
	var suit_cap: Color = Color(0.04, 0.04, 0.05)
	for i in range(positions.size()):
		var chair_pos: Vector3 = Vector3(
				positions[i].x + (0.55 if positions[i].x < FBI_X else -0.55),
				0.0, positions[i].z)
		var back_side: float = -1.0 if positions[i].x < FBI_X else 1.0
		_make_chair(chair_pos, back_side)
		var rig: CharacterRig = _make_character(names[i], positions[i],
				skins[i], suit_shirt, suit_pants, suit_cap,
				false, true, tie_colors[i], 0.0)
		_fbi_rigs.append(rig)


func _build_fbi_screen() -> void:
	var screen_root: Node3D = Node3D.new()
	screen_root.position = Vector3(FBI_X, 0.0, -6.8)
	add_child(screen_root)
	# Корпус огромного проекционного экрана.
	var screen_mat: StandardMaterial3D = _emissive_mat(
			Color(0.05, 0.08, 0.16), 1.1)
	_quad(screen_root, Vector2(11.4, 4.0), Vector3(0.0, 2.9, 0.0), screen_mat)
	var title: Label3D = _make_label(screen_root,
			"FEDERAL BUREAU OF INVESTIGATION — CASE FILE #2026-KOCH",
			64, Color(0.75, 0.9, 1.0), Vector3(0.0, 4.5, 0.06), 2400.0, false)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Три панели улик.
	var panel_x: Array[float] = [-3.7, 0.0, 3.7]
	var panel_titles: Array[String] = [
		"ПАНЕЛЬ 1 (Реальная хронология и /callw)",
		"ПАНЕЛЬ 2 (Прямой IC-повод vs OOC-ассоциации админа)",
		"ПАНЕЛЬ 3 (Конфликт интересов и служебная проверка)",
	]
	var panel_bodies: Array[String] = [
		"• Игрок сбежал и попал в ДТП -> парни сразу вызвали "
			+ "полицию и медиков через /callw по правилам.\n"
			+ "• Luka Stryker приехал ПОСЛЕ этого по IC-звонку друга, "
			+ "в самом ДТП не участвовал.\n"
			+ "• Пострадавший не реагировал, компания в ожидании "
			+ "полиции и скорой общалась в IC.",
		"• Спустя время в радио прозвучала фамилия Ida Koch "
			+ "(созвучна с англ. cock — петух).\n"
			+ "• Реплика \"КОЧЧЧЧЧЧ\" — продолжение диалога друзей "
			+ "(Johnny_Coldwell -> Butch_Callaghan -> Luka_Stryker) "
			+ "и попадание в квенту.\n"
			+ "• Запрет на наказание за личные OOC-ассоциации "
			+ "администратора с интернет-мемами.",
		"• Связка: hoodhero (выдал бан) <-> махи (проверяющий) "
			+ "<-> EBK TALIBAN.\n"
			+ "• Общий тег в профилях: [EBK OFFICIAL] "
			+ "и взаимные переписки.\n"
			+ "• Попытка давления: требование увеличить срок бана "
			+ "за аргументированную защиту + баннер "
			+ "\"| Aimbot :: Activated\" под скрином админа.",
	]
	for i in range(3):
		var panel_mat: StandardMaterial3D = _emissive_mat(
				Color(0.08, 0.11, 0.15), 1.3)
		_fbi_panel_mats.append(panel_mat)
		_fbi_panel_positions.append(
				Vector3(FBI_X + panel_x[i], 2.35, -6.78))
		_quad(screen_root, Vector2(3.4, 2.6),
				Vector3(panel_x[i], 2.35, 0.02), panel_mat)
		var p_title: Label3D = _make_label(screen_root, panel_titles[i],
				34, Color(0.4, 0.9, 1.0),
				Vector3(panel_x[i], 3.4, 0.06), 800.0, false)
		p_title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		var p_body: Label3D = _make_label(screen_root, panel_bodies[i],
				26, Color(0.95, 0.96, 1.0),
				Vector3(panel_x[i], 2.15, 0.06), 800.0, false)
		p_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ---------------------------------------------------------------------------
# Пасхалка: металлический сейф / серверная стойка в углу кабинета ФБР
# ---------------------------------------------------------------------------
func _build_safe() -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(FBI_X + 6.6, 0.0, 5.6)
	add_child(root)
	_safe_pos = Vector3(FBI_X + 6.6, 1.0, 5.6)
	var metal: StandardMaterial3D = _mat(Color(0.35, 0.36, 0.38), 0.4, 0.8)
	var door_metal: StandardMaterial3D = _mat(Color(0.26, 0.27, 0.3), 0.45, 0.7)
	# Корпус сейфа и дверь с ручкой.
	_box(root, Vector3(1.4, 2.0, 1.1), Vector3(0.0, 1.0, 0.0), metal)
	_box(root, Vector3(1.1, 1.6, 0.08),
			Vector3(0.0, 1.05, -0.56), door_metal)
	_cylinder(root, 0.05, 0.3, Vector3(0.4, 1.05, -0.62),
			_mat(Color(0.75, 0.75, 0.78), 0.3, 0.9))
	# Серверная стойка рядом с сейфом и ряд индикаторов.
	var rack_mat: StandardMaterial3D = _mat(Color(0.06, 0.06, 0.07), 0.5, 0.6)
	_box(root, Vector3(0.9, 1.9, 0.7), Vector3(-1.6, 0.95, 0.0), rack_mat)
	var indicator_mat: StandardMaterial3D = _emissive_mat(
			Color(0.2, 1.0, 0.4), 2.5)
	for i in range(6):
		var iy: float = 0.35 + float(i) * 0.27
		_box(root, Vector3(0.5, 0.06, 0.03),
				Vector3(-1.6, iy, -0.36), indicator_mat)


# ---------------------------------------------------------------------------
# Пасхалка №2: красная папка с документами и кружка кофе на столе
# ---------------------------------------------------------------------------
func _build_table_evidence() -> void:
	# Столешница: центр 0.75, толщина 0.14 -> верх на высоте 0.82.
	var folder_mat: StandardMaterial3D = _mat(Color(0.85, 0.08, 0.08), 0.6)
	_box(self, Vector3(0.5, 0.035, 0.66),
			Vector3(FBI_X - 0.35, 0.84, -1.2), folder_mat)
	# Белые документы, выглядывающие из папки.
	_box(self, Vector3(0.44, 0.02, 0.6),
			Vector3(FBI_X - 0.35, 0.865, -1.2),
			_mat(Color(0.95, 0.95, 0.92), 0.8))
	# Кружка кофе с тёмной жидкостью и ручкой.
	var mug_mat: StandardMaterial3D = _mat(Color(0.9, 0.9, 0.92), 0.5)
	_cylinder(self, 0.07, 0.17, Vector3(FBI_X + 0.4, 0.905, -1.0), mug_mat)
	_cylinder(self, 0.06, 0.02, Vector3(FBI_X + 0.4, 0.99, -1.0),
			_mat(Color(0.25, 0.13, 0.06), 0.4))
	_box(self, Vector3(0.04, 0.1, 0.07),
			Vector3(FBI_X + 0.49, 0.9, -1.0), mug_mat)
	# Читаемая подпись над папкой.
	_make_label(self,
			"ДЕЛО №2026: ОБВИНЕНИЕ В ИСПОЛЬЗОВАНИИ НЕЙРОСЕТИ "
			+ "ДЛЯ ГРАМОТНОГО ТЕКСТА", 34,
			Color(1.0, 0.45, 0.4), Vector3(FBI_X - 0.2, 1.5, -1.2), 1000.0)


# ---------------------------------------------------------------------------
# Интерфейс: подсказки, имя ракурса, чит-меню, fade-переход
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.45)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var hints: Label = Label.new()
	hints.text = "WASD + ПКМ — полёт | Tab — камеры (вкл. Admin POV и ФБР) "
	hints.text += "| F — Улица / ФБР | R — повтор | L — фонарик"
	hints.add_theme_font_size_override("font_size", 15)
	hints.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	panel.add_child(hints)
	_view_label = Label.new()
	_view_label.position = Vector2(12.0, 46.0)
	_view_label.add_theme_font_size_override("font_size", 14)
	_view_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_view_label.modulate.a = 0.0
	layer.add_child(_view_label)
	_aimbot_label = Label.new()
	_aimbot_label.text = "| Aimbot :: Activated"
	_aimbot_label.add_theme_font_size_override("font_size", 26)
	_aimbot_label.add_theme_color_override("font_color", Color(1.0, 0.15, 0.15))
	_aimbot_label.add_theme_color_override("font_outline_color",
			Color(0.0, 0.0, 0.0))
	_aimbot_label.add_theme_constant_override("outline_size", 6)
	_aimbot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aimbot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aimbot_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_aimbot_label.offset_top = -70.0
	_aimbot_label.offset_bottom = -24.0
	_aimbot_label.visible = false
	layer.add_child(_aimbot_label)
	# Секретная плашка режима «Глаза Правды» (клавиша H, 4 секунды).
	_truth_panel = PanelContainer.new()
	_truth_panel.set_anchors_preset(Control.PRESET_CENTER)
	_truth_panel.offset_left = -340.0
	_truth_panel.offset_right = 340.0
	_truth_panel.offset_top = -70.0
	_truth_panel.offset_bottom = 70.0
	var truth_style: StyleBoxFlat = StyleBoxFlat.new()
	truth_style.bg_color = Color(0.02, 0.08, 0.04, 0.82)
	truth_style.border_color = Color(0.2, 1.0, 0.45)
	truth_style.set_border_width_all(2)
	truth_style.set_corner_radius_all(10)
	truth_style.content_margin_left = 24.0
	truth_style.content_margin_right = 24.0
	truth_style.content_margin_top = 14.0
	truth_style.content_margin_bottom = 14.0
	_truth_panel.add_theme_stylebox_override("panel", truth_style)
	_truth_panel.visible = false
	layer.add_child(_truth_panel)
	var truth_label: Label = Label.new()
	truth_label.text = "СИСТЕМНЫЙ АНАЛИЗ: Состав нарушения 2.1 не обнаружен "
	truth_label.text += "(0 из 6 пунктов). Апелляция одобрена."
	truth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	truth_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	truth_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	truth_label.add_theme_font_size_override("font_size", 21)
	truth_label.add_theme_color_override("font_color",
			Color(0.55, 1.0, 0.65))
	truth_label.add_theme_color_override("font_outline_color",
			Color(0.0, 0.0, 0.0))
	truth_label.add_theme_constant_override("outline_size", 4)
	_truth_panel.add_child(truth_label)
	# Полноэкранный ColorRect для fade-out / fade-in между актами.
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


# ---------------------------------------------------------------------------
# Камера и 5 фиксированных ракурсов
# ---------------------------------------------------------------------------
func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.current = true
	add_child(_camera)
	# Интерактивный фонарик, дочерний узел активной камеры (клавиша L).
	_flashlight = SpotLight3D.new()
	_flashlight.light_energy = 4.5
	_flashlight.light_color = Color(1.0, 0.96, 0.88)
	_flashlight.spot_range = 28.0
	_flashlight.spot_angle = 32.0
	_flashlight.shadow_enabled = true
	_flashlight.visible = true
	_flashlight.position = Vector3(0.0, 0.0, -0.3)
	_camera.add_child(_flashlight)
	_view_positions = [
		Vector3(14.0, 11.0, 16.0),
		Vector3(4.0, 28.0, 6.0),
		Vector3(1.8, 2.0, -1.2),
		Vector3(FBI_X, 4.2, 5.8),
		Vector3(FBI_X, 2.4, -1.0),
	]
	_view_targets = [
		Vector3(-1.0, 1.5, GROUP_Z),
		Vector3(0.0, 0.5, GROUP_Z),
		Vector3(0.5, 1.6, GROUP_Z - 0.3),
		Vector3(FBI_X, 2.0, -6.8),
		Vector3(FBI_X, 2.7, -6.8),
	]
	_view_names = [
		"Улица ЛА — общий план (сферы слышимости)",
		"Admin POV — полёт администратора hoodhero",
		"Улица ЛА — крупный план диалога",
		"Отдел ФБР — общий план брифинг-зала",
		"Отдел ФБР — крупный план Кейс-файла",
	]
	_apply_view(0, 0.0)


func _apply_view(index: int, duration: float) -> void:
	_view_index = index
	_location = 1 if index >= 3 else 0
	var pos: Vector3 = _view_positions[index]
	var target: Vector3 = _view_targets[index]
	var dir: Vector3 = (target - pos).normalized()
	var basis: Basis = Basis.looking_at(dir, Vector3.UP)
	var euler: Vector3 = basis.get_euler(EulerOrder.EULER_ORDER_YXZ)
	var current_yaw: float = _camera.rotation.y
	while euler.y - current_yaw > PI:
		euler.y -= TAU
	while euler.y - current_yaw < -PI:
		euler.y += TAU
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	if duration <= 0.0:
		_camera.position = pos
		_camera.rotation = euler
	else:
		_cam_tween = create_tween().set_parallel(true)
		_cam_tween.tween_property(_camera, "position", pos,
				duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_cam_tween.tween_property(_camera, "rotation", euler,
				duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_show_view_name(_view_names[index])


func _cycle_camera() -> void:
	_apply_view((_view_index + 1) % VIEW_COUNT, 1.4)


func _toggle_location() -> void:
	if _location == 0:
		_apply_view(3, 0.0)
	else:
		_apply_view(0, 0.0)


func _show_view_name(text: String) -> void:
	_view_label.text = "Камера: " + text
	_view_label.modulate.a = 1.0
	_view_label_timer = 2.5


# ---------------------------------------------------------------------------
# Таймлайн Акта 1 и переход во второй акт
# ---------------------------------------------------------------------------
func _build_timeline() -> void:
	_timeline.clear()
	_timeline.append(_make_event(0.0, _on_system_mark))
	_timeline.append(_make_event(1.5, _on_luka_walk_start))
	_timeline.append(_make_event(3.5, _on_ic_status))
	_timeline.append(_make_event(5.5, _on_radio_text))
	_timeline.append(_make_event(7.5, _on_johnny_speaks))
	_timeline.append(_make_event(9.5, _on_butch_speaks))
	_timeline.append(_make_event(11.0, _on_luka_laughs))
	_timeline.append(_make_event(12.5, _on_luka_shouts))
	_timeline.append(_make_event(14.0, _on_chronology_confirmed))
	_timeline.append(_make_event(15.5, _on_act_transition))


func _make_event(time: float, action: Callable) -> TimelineEvent:
	var e: TimelineEvent = TimelineEvent.new()
	e.time = time
	e.action = action
	return e


func _on_system_mark() -> void:
	_system_label.text = "[СИСТЕМА]: Вызов полиции и медиков (/callw) "
	_system_label.text += "уже оформлен по всем правилам."
	_system_label.modulate.a = 1.0
	_system_label.visible = true


func _on_luka_walk_start() -> void:
	_luka.is_walking = true
	_luka.walk_progress = 0.0


func _on_ic_status() -> void:
	_ic_label.text = "[IC-ДИАЛОГ]: Компания стоит в ожидании полиции "
	_ic_label.text += "и медиков, пострадавший не реагирует, "
	_ic_label.text += "друзья общаются и смеются между собой."
	_ic_label.modulate.a = 1.0
	_ic_label.visible = true


func _on_radio_text() -> void:
	_radio_label.text = "[RADIO]: Говорит какая-то Ида КОЧ..."
	_radio_label.modulate.a = 1.0
	_radio_label.visible = true
	if _radio_tween != null and _radio_tween.is_valid():
		_radio_tween.kill()
	_radio_tween = create_tween()
	_radio_tween.tween_interval(2.0)
	_radio_tween.tween_property(_radio_label, "modulate:a", 0.0, 0.4)
	_radio_tween.tween_callback(_hide_label.bind(_radio_label))


func _on_johnny_speaks() -> void:
	_show_chat(_johnny, "Что за бред у меня в телефоне играет? "
			+ "Какая-то Ида КОЧ.", 52, Color.WHITE, 1.9)


func _on_butch_speaks() -> void:
	_show_chat(_butch, "КОЧ.", 52, Color.WHITE, 1.4)


func _on_luka_laughs() -> void:
	_show_chat(_luka, "Хахахзаха", 52, Color(1.0, 0.9, 0.5), 1.4)


func _on_luka_shouts() -> void:
	_show_chat(_luka, "КОЧЧЧЧЧЧ!", 110, Color(1.0, 0.35, 0.25), 3.0)
	_shout_active = true
	_shout_timer = 2.2


func _on_chronology_confirmed() -> void:
	_air_label.text = "ХРОНОЛОГИЯ ПОДТВЕРЖДЕНА. "
	_air_label.text += "ПЕРЕДАЧА ДЕЛА В ОТДЕЛ ФБР..."
	_air_label.visible = true
	if _air_tween != null and _air_tween.is_valid():
		_air_tween.kill()
	_air_tween = create_tween()
	_air_tween.tween_property(_air_label, "modulate:a", 1.0, 1.0)


func _on_act_transition() -> void:
	# Плавный fade-out, телепорт камеры в брифинг-зал ФБР, fade-in.
	if _act_tween != null and _act_tween.is_valid():
		_act_tween.kill()
	_act_tween = create_tween()
	_act_tween.tween_property(_fade_rect, "color:a", 1.0, 0.8) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_act_tween.tween_callback(_enter_fbi_after_fade)
	_act_tween.tween_property(_fade_rect, "color:a", 0.0, 0.8) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _enter_fbi_after_fade() -> void:
	_apply_view(3, 0.0)


func _show_chat(rig: CharacterRig, text: String, font_size: int,
		color: Color, duration: float) -> void:
	var existing: Tween = _rig_chat_tweens.get(rig)
	if existing != null and existing.is_valid():
		existing.kill()
	rig.chat_label.text = text
	rig.chat_label.font_size = font_size
	rig.chat_label.modulate = color
	rig.chat_label.position = rig.chat_base_pos
	rig.chat_label.visible = true
	var tween: Tween = create_tween()
	tween.tween_interval(duration)
	tween.tween_property(rig.chat_label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_hide_label.bind(rig.chat_label))
	_rig_chat_tweens[rig] = tween


func _hide_label(target: Label3D) -> void:
	# У Label3D (Node3D) нет метода hide() — только свойство visible.
	target.visible = false


# ---------------------------------------------------------------------------
# Перезапуск всей реконструкции с 0.0 секунды (клавиша R)
# ---------------------------------------------------------------------------
func _restart_timeline() -> void:
	for tween in _misc_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_misc_tweens.clear()
	for rig_key in _rig_chat_tweens:
		var active: Tween = _rig_chat_tweens[rig_key]
		if active != null and active.is_valid():
			active.kill()
	_rig_chat_tweens.clear()
	if _radio_tween != null and _radio_tween.is_valid():
		_radio_tween.kill()
	if _air_tween != null and _air_tween.is_valid():
		_air_tween.kill()
	if _act_tween != null and _act_tween.is_valid():
		_act_tween.kill()
	if _luka_turn_tween != null and _luka_turn_tween.is_valid():
		_luka_turn_tween.kill()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_scene_time = 0.0
	for e in _timeline:
		e.fired = false
	# Luka снова стоит в 14 метрах и ещё не идёт к компании.
	_luka.is_walking = false
	_luka.walk_progress = 0.0
	_luka.position = _luka.home_position
	_luka.rotation.y = _luka.walk_facing_yaw
	_luka.body_root.position.y = 0.0
	_luka.left_leg.rotation.x = 0.0
	_luka.right_leg.rotation.x = 0.0
	_luka.left_arm.rotation.x = 0.0
	_luka.right_arm.rotation.x = 0.0
	# Сбрасываем все подписи.
	var street_rigs: Array[CharacterRig] = [
		_johnny, _butch, _steve, _fletcher, _luka, _erling,
	]
	var all_rigs: Array[CharacterRig] = []
	all_rigs.append_array(street_rigs)
	all_rigs.append_array(_fbi_rigs)
	for rig in all_rigs:
		rig.chat_label.visible = false
		rig.chat_label.modulate.a = 1.0
		rig.chat_label.position = rig.chat_base_pos
	_radio_label.visible = false
	_radio_label.modulate.a = 1.0
	# Системная отметка - исходный факт, видна сразу с 0.0 секунды.
	_system_label.text = "[СИСТЕМА]: Вызов полиции и медиков (/callw) "
	_system_label.text += "уже оформлен по всем правилам."
	_system_label.modulate.a = 1.0
	_system_label.visible = true
	_ic_label.visible = false
	_ic_label.modulate.a = 1.0
	_air_label.visible = false
	_air_label.modulate.a = 0.0
	_shout_active = false
	_shout_timer = 0.0
	_aimbot_label.visible = false
	_aimbot_timer = 0.0
	_aimbot_cooldown = 0.0
	_truth_panel.visible = false
	_truth_timer = 0.0
	_apply_view(0, 0.0)


# ---------------------------------------------------------------------------
# Кадровая логика
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_scene_time += delta
	for e in _timeline:
		if not e.fired and _scene_time >= e.time:
			e.fired = true
			e.action.call()
	_update_luka_walk(delta)
	if _shout_active:
		_shout_timer -= delta
		_luka.chat_label.position = _luka.chat_base_pos \
				+ Vector3(_rng.randf_range(-0.05, 0.05),
				_rng.randf_range(-0.05, 0.05), 0.0)
		if _shout_timer <= 0.0:
			_shout_active = false
			_luka.chat_label.position = _luka.chat_base_pos
	_update_truth_panel(delta)
	_update_aimbot(delta)
	_update_panel_highlight(delta)
	_update_camera(delta)
	if _view_label_timer > 0.0:
		_view_label_timer -= delta
		_view_label.modulate.a = clampf(_view_label_timer / 0.6, 0.0, 1.0)


func _update_luka_walk(delta: float) -> void:
	if not _luka.is_walking:
		return
	_luka.walk_progress += delta / WALK_DURATION
	var t: float = clampf(_luka.walk_progress, 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	_luka.position = _luka.home_position.lerp(_luka.walk_target, eased)
	var phase: float = _scene_time * 8.5
	_luka.body_root.position.y = absf(sin(phase)) * 0.05
	_luka.left_leg.rotation.x = sin(phase) * 0.5
	_luka.right_leg.rotation.x = -sin(phase) * 0.5
	_luka.left_arm.rotation.x = -sin(phase) * 0.35
	_luka.right_arm.rotation.x = sin(phase) * 0.35
	if t >= 1.0:
		_luka.is_walking = false
		_luka.body_root.position.y = 0.0
		_luka.left_leg.rotation.x = 0.0
		_luka.right_leg.rotation.x = 0.0
		_luka.left_arm.rotation.x = 0.0
		_luka.right_arm.rotation.x = 0.0
		_luka_turn_tween = create_tween()
		_luka_turn_tween.tween_property(_luka, "rotation:y", PI, 0.8) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _update_camera(delta: float) -> void:
	var speed: float = 6.0
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= 3.0
	var basis: Basis = _camera.global_transform.basis
	var move: Vector3 = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		move -= basis.z
	if Input.is_physical_key_pressed(KEY_S):
		move += basis.z
	if Input.is_physical_key_pressed(KEY_A):
		move -= basis.x
	if Input.is_physical_key_pressed(KEY_D):
		move += basis.x
	if Input.is_physical_key_pressed(KEY_SPACE):
		move += Vector3.UP
	if Input.is_physical_key_pressed(KEY_CTRL):
		move -= Vector3.UP
	if move.length_squared() > 0.0001:
		if _cam_tween != null and _cam_tween.is_valid():
			_cam_tween.kill()
		_camera.global_position += move.normalized() * speed * delta


func _update_aimbot(delta: float) -> void:
	if _aimbot_cooldown > 0.0:
		_aimbot_cooldown -= delta
	if _aimbot_timer > 0.0:
		_aimbot_timer -= delta
		if _aimbot_timer <= 0.0:
			_aimbot_label.visible = false
			_aimbot_cooldown = 4.0
	elif _aimbot_cooldown <= 0.0:
		var dist: float = _camera.global_position.distance_to(_safe_pos)
		if dist < SAFE_DISTANCE:
			_aimbot_label.visible = true
			_aimbot_timer = 3.0


func _update_truth_panel(delta: float) -> void:
	# Плашка «Глаза Правды» держится на экране ровно 4 секунды.
	if _truth_timer > 0.0:
		_truth_timer -= delta
		if _truth_timer <= 0.0:
			_truth_panel.visible = false


func _update_panel_highlight(delta: float) -> void:
	# Панели Кейс-файла вспыхивают, когда камера подлетает к ним вплотную.
	if _location != 1:
		return
	var blend: float = clampf(delta * 6.0, 0.0, 1.0)
	for i in range(_fbi_panel_mats.size()):
		var dist: float = _camera.global_position.distance_to(
				_fbi_panel_positions[i])
		var target_energy: float = 4.0 if dist < 4.5 else 1.3
		var mat: StandardMaterial3D = _fbi_panel_mats[i]
		mat.emission_energy_multiplier = lerpf(
				mat.emission_energy_multiplier, target_energy, blend)


# ---------------------------------------------------------------------------
# Ввод: мышь, Tab, F, R
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_held = mb.pressed
			if mb.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion:
		if _rmb_held:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _cam_tween != null and _cam_tween.is_valid():
				_cam_tween.kill()
			_camera.rotation.y -= mm.relative.x * 0.0028
			_camera.rotation.x = clampf(
					_camera.rotation.x - mm.relative.y * 0.0028, -1.55, 1.55)
	elif event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_TAB:
				_cycle_camera()
			elif k.physical_keycode == KEY_F:
				_toggle_location()
			elif k.physical_keycode == KEY_R:
				_restart_timeline()
			elif k.physical_keycode == KEY_L:
				_flashlight.visible = not _flashlight.visible
			elif k.physical_keycode == KEY_H:
				_truth_panel.visible = true
				_truth_timer = 4.0


# ---------------------------------------------------------------------------
# Вспомогательные конструкторы геометрии и материалов
# ---------------------------------------------------------------------------
func _mat(color: Color, roughness: float = 0.9,
		metallic: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _emissive_mat(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		operation: CSGShape3D.Operation = CSGShape3D.OPERATION_UNION) -> CSGBox3D:
	var box: CSGBox3D = CSGBox3D.new()
	box.size = size
	box.position = pos
	box.material = mat
	box.operation = operation
	parent.add_child(box)
	return box


func _cylinder(parent: Node3D, radius: float, height: float, pos: Vector3,
		mat: Material, sides: int = 20) -> CSGCylinder3D:
	var cyl: CSGCylinder3D = CSGCylinder3D.new()
	cyl.radius = radius
	cyl.height = height
	cyl.sides = sides
	cyl.position = pos
	cyl.material = mat
	parent.add_child(cyl)
	return cyl


func _sphere(parent: Node3D, radius: float, pos: Vector3,
		mat: Material) -> CSGSphere3D:
	var sph: CSGSphere3D = CSGSphere3D.new()
	sph.radius = radius
	sph.radial_segments = 20
	sph.rings = 12
	sph.smooth_faces = true
	sph.position = pos
	sph.material = mat
	parent.add_child(sph)
	return sph


func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	# Капсулы персонажей: CapsuleMesh (в Godot нет CSGCapsule3D).
	var cap_mesh: CapsuleMesh = CapsuleMesh.new()
	cap_mesh.radius = radius
	cap_mesh.height = height
	cap_mesh.material = mat
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.mesh = cap_mesh
	cap.position = pos
	parent.add_child(cap)
	return cap


func _quad(parent: Node3D, size: Vector2, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _limb(parent: Node3D, pivot_pos: Vector3, radius: float,
		length: float, mat: Material) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_capsule(pivot, radius, length, Vector3(0.0, -length * 0.5, 0.0), mat)
	return pivot


func _make_label(parent: Node3D, text: String, font_size: int, color: Color,
		pos: Vector3, width: float = 700.0,
		billboard: bool = true) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.004
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = width
	label.position = pos
	parent.add_child(label)
	return label


func _make_radial_texture(size: int = 128) -> Texture2D:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var d: float = Vector2(
					float(x) - center, float(y) - center).length() / center
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)

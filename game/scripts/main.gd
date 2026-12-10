extends Node2D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const ENEMY_SCRIPT = preload("res://scripts/enemy.gd")
const PROJECTILE_SCRIPT = preload("res://scripts/projectile.gd")
const XP_ORB_SCRIPT = preload("res://scripts/xp_orb.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")
const MANOR_SCRIPT = preload("res://scripts/ruined_manor.gd")
# Isolated contact animations render above actors; other elements keep their existing layer.
const METAL_VFX_SCRIPT = preload("res://scripts/metal_vfx.gd")
const EARTH_THUNDER_VFX_SCRIPT = preload("res://scripts/earth_thunder_vfx.gd")
const GROUND_AREA_VFX_SCRIPT = preload("res://scripts/ground_area_vfx.gd")
const FIRE_WATER_VFX_SCRIPT = preload("res://scripts/fire_water_vfx.gd")
# Dense animated sea of flames with natural edges and separate evolved waves.
const BOSS_COMBAT = preload("res://scripts/boss_combat.gd")
const BOSS_VFX_SCRIPT = preload("res://scripts/boss_vfx.gd")
const WOOD_VFX_SCRIPT = preload("res://scripts/wood_vfx.gd")
const FIRE_FIELD_VFX_SCRIPT = preload("res://scripts/fire_field_vfx.gd")
const AREA_DEPTH_VFX_SCRIPT = preload("res://scripts/area_depth_vfx.gd")
const ULTIMATE_SCRIPT = preload("res://scripts/ultimate_system.gd")
const FUSION_SCRIPT = preload("res://scripts/fusion_ultimate_system.gd")
const FUSION_RECIPES = preload("res://scripts/fusion_recipes.gd")
const ULTIMATE_COORDINATOR = preload("res://scripts/ultimate_cast_coordinator.gd")
const FUSION_MATERIAL := "两仪合道符"
const ALTAR_SCRIPT = preload("res://scripts/altar_challenge.gd")
const DAMAGE_NUMBERS = preload("res://scripts/damage_numbers.gd")
const HEAL_PICKUP = preload("res://scripts/heal_pickup.gd")
const COMBAT_DISPLAY = preload("res://scripts/combat_display.gd")
const ELITE_TIMES := [90.0,150.0,210.0,270.0,330.0,390.0,450.0,555.0,645.0]
const HEAL_CAP := 2

const WORLD_SIZE := Vector2(2400.0, 1600.0)
const MAX_ENEMIES := 100
const BOSS_PHASE_ENEMY_CAP := 24
# Future chapter configs replace this entire UI profile with the chapter boss's name and portrait.
# Current prototype only contains the first chapter boss; no other chapters are implied.
const DEFAULT_STAGE_BOSS_PROFILE := {"id":"ruined_manor", "name":"义庄尸王", "portrait_path":"res://assets/sprites/enemy_boss.svg", "spawn_time":480.0}

var player
var manor
var hud
var gameplay_camera: Camera2D
var metal_vfx_layer: Node2D
var earth_ground_vfx_layer: Node2D
var earth_thunder_hit_vfx_layer: Node2D
var fire_water_ground_vfx_layer: Node2D
var fire_water_hit_vfx_layer: Node2D
var area_depth_vfx_layer: Node2D
var ultimate: Node2D
var secondary_ultimate: Node2D
var fusion_ultimate: Node2D
var ultimate_coordinator
var fusion_offer_seen := false
var fusion_confirmation_token := 0
var fusion_confirmation_id := ""
var fusion_return_state := "playing"
var altar: Node2D
var damage_numbers: Node2D
var heal_pickups: Array[Node2D]=[]
var elite_spawned_count := 0
var elite_kills := 0
var elite_next_time := 90.0
var run_merit := 0
var account_merit := 0
var merit_save_path := "user://merit.cfg"
var wood_ground_vfx_layer: Node2D
var wood_bind_vfx_layer: Node2D
var wood_vines: Array[Dictionary] = []
var boss_ground_vfx_layer: Node2D
var boss_hit_vfx_layer: Node2D
var boss_hazards: Array[Dictionary] = []
var enemies: Array = []
var projectiles: Array = []
var xp_orbs: Array = []

var state: String = "playing"
var elapsed_seconds: float = 0.0
var kills: int = 0
var spawn_timer: float = 0.6
var attack_timer: float = 0.4
var active_skill_cooldown: float = 0.0
var active_skill_base_cooldown: float = 12.0
var active_skill_effect_time: float = 0.0
const ACTIVE_SKILL_EFFECT_DURATION := 0.34
const ACTIVE_SKILL_RADIUS := 155.0
const BASIC_ATTACK_RANGE := 420.0
const AUTO_SKILL_RANGE := 460.0
const BASIC_PROJECTILE_MAX_RANGE := 500.0
const AUTO_SKILL_PROJECTILE_MAX_RANGE := 540.0
const CHAIN_HOP_RANGE := 150.0
const MAX_CHAIN_DISTANCE_FROM_PLAYER := 520.0
const SECONDARY_CHASE_RANGE := 180.0
const WATER_FIELD_VISUAL_DURATION := 1.6
const ICE_FIELD_VISUAL_DURATION := 2.25
const ICE_FIELD_SLOW_DURATION := 2.25
const ICE_FIELD_SLOW_MULTIPLIER := 0.40
const ICE_FIELD_FREEZE_DURATION := 0.55
const WATER_BASE_SLOW_DURATION := 1.6
const WATER_BASE_SLOW_MULTIPLIER := 0.50
const WATER_FIELD_SCAN_INTERVAL := 0.10
# At most two full enemy rosters per short-lived field; stale IDs are pruned.
const MAX_WATER_FIELD_CONTACTS := MAX_ENEMIES * 2
const MAX_AUTO_SKILL_SLOTS := 4
const MAX_ARTIFACT_SLOTS := 3
# Three shared refreshes per stage, never per level-up popup.
const REROLLS_PER_STAGE := 3
const MIN_PRIMARY_BREAKTHROUGH_PLAYER_LEVEL := 6
const PRIMARY_BREAKTHROUGH_OFFER_CHANCE := 0.45

const AUTO_SKILL_DEFS := {
	"fire_talisman": {"name": "火符", "desc": "自动索敌投射火符，命中附加灼烧", "upgrade_desc": "火符伤害与灼烧效果提升", "damage": 15.0, "cooldown": 1.65},
	"thunder_talisman": {"name": "雷符", "desc": "雷符爆发，可对附近尸群传导", "upgrade_desc": "雷符伤害提升，传导更强", "damage": 22.0, "cooldown": 2.15},
	"copper_coin_sword": {"name": "铜钱剑", "desc": "御使铜钱剑追击敌人，强化贯穿或回旋", "upgrade_desc": "铜钱剑伤害与出手频率提升", "damage": 17.0, "cooldown": 1.8},
	"peachwood_sword": {"name": "青藤缚邪", "desc": "召唤青藤追踪并缠绕邪祟，造成两段伤害", "upgrade_desc": "提升青藤伤害与缠绕时长", "damage": 16.0, "cooldown": 1.9},
	"water_array": {"name": "寒潮阵", "desc": "命中造成范围伤害，水滩内普通敌人减速50%，基础1.6秒", "upgrade_desc": "扩大寒潮阵范围，强化冰霜伤害与减速", "damage": 10.0, "cooldown": 3.0},
	"earth_formation": {"name": "地刺", "desc": "目标脚下地面裂开，岩刺突起造成范围伤害与击退", "upgrade_desc": "地刺覆盖范围与岩刺伤害提升", "damage": 21.0, "cooldown": 2.8}
}

const ARTIFACT_DEFS := {
	"cold_relic": {"name": "寒魄法器", "desc": "寒潮阵每级伤害/减速时长+12%", "icon": "cold_relic"},
	"thunder_seal": {"name": "天雷法印", "desc": "每级雷符伤害 +15%", "icon": "thunder_seal"},
	"talisman_scroll": {"name": "符箓秘卷", "desc": "每级火符伤害 +12%", "icon": "talisman_scroll"},
	"sword_manual": {"name": "御剑诀", "desc": "每级铜钱剑伤害 +12%", "icon": "sword_manual"},
	"formation_manual": {"name": "镇岳真解", "desc": "每级地刺伤害 +12%", "icon": "formation_manual"},
	"body_jade": {"name": "护身玉", "desc": "每级受到的接触伤害降低 8%", "icon": "body_jade"}
}

const GENERAL_UPGRADE_DEFS := {
	"swift_step": {"name": "身法", "desc": "移动速度提高 8%", "icon": "swift_step"},
	"spirit_gain": {"name": "纳气", "desc": "灵气获取效率提高 15%", "icon": "spirit_gain"},
	"spirit_sense": {"name": "广纳", "desc": "灵气拾取范围提高 25%", "icon": "spirit_sense"},
	"vitality": {"name": "强身", "desc": "最大生命 +200，并恢复 200 生命", "icon": "vitality"}
}

const SKILL_BRANCHES := {
	"fire_talisman": [
		{"id": "flame", "name": "烈焰", "desc": "灼烧持续更久，持续伤害显著提高"},
		{"id": "spread", "name": "散符", "desc": "每次出手额外追击一名敌人"}
	],
	"thunder_talisman": [
		{"id": "chain", "name": "连锁", "desc": "雷击可向更多附近敌人传导"},
		{"id": "heaven", "name": "天罚", "desc": "大幅提高单次雷击伤害，减少传导"}
	],
	"copper_coin_sword": [
		{"id": "pierce", "name": "贯穿", "desc": "命中后穿透效果波及附近敌人"},
		{"id": "return", "name": "回旋", "desc": "命中后追加一次回旋伤害"}
	],
	"peachwood_sword": [
		{"id": "guardian", "name": "噬灵", "desc": "提高缠绕伤害并汲取少量生命"},
		{"id": "chase", "name": "蔓生", "desc": "青藤分裂，额外捕获一名邪祟"}
	],
	"water_array": [
		{"id": "cold", "name": "寒流", "desc": "大幅延长减速，为冰系进化铺路"},
		{"id": "tide", "name": "潮涌", "desc": "扩大水阵范围，覆盖更多敌人"}
	],
	"earth_formation": [
		{"id": "mountain", "name": "镇岳", "desc": "扩大地刺覆盖范围并强化击退"},
		{"id": "earthspike", "name": "穿岩", "desc": "岩刺更加集中，牺牲部分控制换取更高爆发伤害"}
	]
}

const ELEMENT_DEFS := {
	"metal": {"name": "金", "skill_id": "copper_coin_sword", "cultivation_name": "剑意凝锋", "cultivation_desc": "铜钱剑伤害提高 8%，强化贯穿与剑气", "icon": "cultivation_metal", "artifact_id": "sword_manual", "evolution_id": "golden_sword_array", "evolution_name": "金锋剑阵", "evolution_desc": "铜钱剑命中后追加两段金色剑气，斩击附近敌人", "effect": "slash"},
	"wood": {"name": "木", "skill_id": "peachwood_sword", "cultivation_name": "青木回生", "cultivation_desc": "击杀敌人时恢复少量生命，每级提高恢复量", "icon": "cultivation_wood", "artifact_id": "body_jade", "evolution_id": "greenwood_guardian", "evolution_name": "万藤锁魂", "evolution_desc": "多个根点萌生粗壮青藤，同时缠绕多名敌人", "effect": "wood"},
	"water": {"name": "水", "skill_id": "water_array", "cultivation_name": "清泉回元", "cultivation_desc": "每秒恢复少量生命；专精时可继续强化续航", "icon": "cultivation_water", "artifact_id": "cold_relic", "evolution_id": "ice_array", "evolution_name": "冰魄阵", "evolution_desc": "冰域持续2.25秒，普通敌人减速60%并短暂冻结，入域生效", "effect": "water"},
	"fire": {"name": "火", "skill_id": "fire_talisman", "cultivation_name": "余烬续燃", "cultivation_desc": "延长火焰区域并提高灼烧伤害", "icon": "cultivation_fire", "artifact_id": "talisman_scroll", "evolution_id": "heavenfire_array", "evolution_name": "焚天符阵", "evolution_desc": "火符命中后留下持续燃烧的火场，强化范围压制", "effect": "fire"},
	"earth": {"name": "土", "skill_id": "earth_formation", "cultivation_name": "地脉回响", "cultivation_desc": "扩大地刺覆盖范围并强化击退", "icon": "cultivation_earth", "artifact_id": "formation_manual", "evolution_id": "earth_seal", "evolution_name": "镇岳神印", "evolution_desc": "地刺进化为多格岩刺与地裂震波，强化压制与击退", "effect": "earth"},
	"thunder": {"name": "雷", "skill_id": "thunder_talisman", "cultivation_name": "引雷蓄势", "cultivation_desc": "雷符连锁伤害提高，水系湿润目标更易传导", "icon": "cultivation_thunder", "artifact_id": "thunder_seal", "evolution_id": "five_thunder", "evolution_name": "五雷敕令", "evolution_desc": "雷击爆发与连锁清场强化，传导目标数仍有上限", "effect": "lightning"}
}

var primary_element: String = ""
var secondary_element: String = ""
const SECONDARY_MATERIAL := "合道残印"
var element_cultivation_levels: Dictionary = {"metal": 0, "wood": 0, "water": 0, "fire": 0, "earth": 0, "thunder": 0}
var water_recovery_accumulator: float = 0.0
var heal_charges: int = 2
var boss_spawned: bool = false
var stage_boss_profile: Dictionary = DEFAULT_STAGE_BOSS_PROFILE.duplicate(true)
var level_cards: Array[Dictionary] = []
var rerolls_remaining: int = REROLLS_PER_STAGE
var skills: Dictionary = {}
var skill_cooldowns: Dictionary = {}
var artifacts: Dictionary = {}
var general_upgrade_levels: Dictionary = {"swift_step": 0, "spirit_gain": 0, "spirit_sense": 0, "vitality": 0}
var active_skill_level: int = 1
var skill_effects: Array[Dictionary] = []
var fire_zones: Array[Dictionary] = []
var pending_area_attacks: Array[Dictionary] = []
var fire_zone_timer: float = 3.5

var joystick_touch_id: int = -1


func _ready() -> void:
	randomize()
	queue_redraw()

	manor = MANOR_SCRIPT.new()
	manor.name = "RuinedManor"
	manor.z_index = -1
	add_child(manor)
	player = PLAYER_SCRIPT.new()
	player.manor = manor
	player.main_ref = self
	player.position = WORLD_SIZE * 0.5
	player.visible = true
	player.z_as_relative = false
	player.z_index = manor.depth(player.position.y+30.0)
	add_child(player)

	metal_vfx_layer = METAL_VFX_SCRIPT.new()
	metal_vfx_layer.name = "MetalVFX"
	metal_vfx_layer.main_ref = self
	metal_vfx_layer.z_index = 502
	add_child(metal_vfx_layer)
	earth_ground_vfx_layer = EARTH_THUNDER_VFX_SCRIPT.new()
	earth_ground_vfx_layer.name = "EarthGroundVFX"
	earth_ground_vfx_layer.main_ref = self
	earth_ground_vfx_layer.ground_layer = true
	earth_ground_vfx_layer.z_index = 12
	earth_ground_vfx_layer.material = manor.ground_mask_material
	add_child(earth_ground_vfx_layer)
	earth_thunder_hit_vfx_layer = EARTH_THUNDER_VFX_SCRIPT.new()
	earth_thunder_hit_vfx_layer.name = "EarthThunderHitVFX"
	earth_thunder_hit_vfx_layer.main_ref = self
	earth_thunder_hit_vfx_layer.z_index = 503
	add_child(earth_thunder_hit_vfx_layer)
	fire_water_ground_vfx_layer = FIRE_WATER_VFX_SCRIPT.new()
	fire_water_ground_vfx_layer.name = "FireWaterGroundVFX"
	fire_water_ground_vfx_layer.main_ref = self
	fire_water_ground_vfx_layer.ground_layer = true
	fire_water_ground_vfx_layer.z_index = 11
	fire_water_ground_vfx_layer.material = manor.ground_mask_material
	add_child(fire_water_ground_vfx_layer)
	fire_water_hit_vfx_layer = FIRE_WATER_VFX_SCRIPT.new()
	fire_water_hit_vfx_layer.name = "FireWaterHitVFX"
	fire_water_hit_vfx_layer.main_ref = self
	fire_water_hit_vfx_layer.z_index = 504
	add_child(fire_water_hit_vfx_layer)

	wood_ground_vfx_layer = WOOD_VFX_SCRIPT.new()
	wood_ground_vfx_layer.main_ref = self
	wood_ground_vfx_layer.z_index = 13
	add_child(wood_ground_vfx_layer)
	wood_bind_vfx_layer = WOOD_VFX_SCRIPT.new()
	wood_bind_vfx_layer.main_ref = self
	wood_bind_vfx_layer.ground_layer = false
	wood_bind_vfx_layer.z_index = 501
	add_child(wood_bind_vfx_layer)

	boss_ground_vfx_layer = BOSS_VFX_SCRIPT.new()
	boss_ground_vfx_layer.name = "BossGroundVFX"
	boss_ground_vfx_layer.main_ref = self
	boss_ground_vfx_layer.z_index = 15
	add_child(boss_ground_vfx_layer)
	area_depth_vfx_layer = AREA_DEPTH_VFX_SCRIPT.new()
	area_depth_vfx_layer.main_ref = self
	area_depth_vfx_layer.name = "AreaDepthVFX"
	add_child(area_depth_vfx_layer)
	ultimate=ULTIMATE_SCRIPT.new()
	ultimate.main_ref=self
	add_child(ultimate)
	secondary_ultimate=ULTIMATE_SCRIPT.new()
	secondary_ultimate.main_ref=self
	secondary_ultimate.secondary_slot=true
	add_child(secondary_ultimate)
	fusion_ultimate=FUSION_SCRIPT.new()
	fusion_ultimate.main_ref=self
	add_child(fusion_ultimate)
	ultimate_coordinator=ULTIMATE_COORDINATOR.new()
	ultimate_coordinator.main_ref=self
	altar=ALTAR_SCRIPT.new()
	altar.main_ref=self
	altar.z_index=8
	altar.material=manor.ground_mask_material
	add_child(altar)
	damage_numbers=DAMAGE_NUMBERS.new()
	damage_numbers.z_index=509
	add_child(damage_numbers)
	var saved_merit:=ConfigFile.new()
	if saved_merit.load(merit_save_path)==OK:
		account_merit=int(saved_merit.get_value("progress","merit",0))
	boss_hit_vfx_layer = BOSS_VFX_SCRIPT.new()
	boss_hit_vfx_layer.name = "BossHitVFX"
	boss_hit_vfx_layer.main_ref = self
	boss_hit_vfx_layer.ground_layer = false
	boss_hit_vfx_layer.z_index = 505
	add_child(boss_hit_vfx_layer)

	# Create the screen-space UI and opening wave before activating the camera.
	# This keeps the game playable even if a camera API behaves differently on a local engine build.
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	canvas.follow_viewport_enabled = false
	add_child(canvas)
	hud = HUD_SCRIPT.new()
	hud.main_ref = self
	hud.visible = true
	hud.z_as_relative = false
	hud.z_index = 100
	canvas.add_child(hud)

	manor.update_flow(player.position)
	for i in range(7):
		spawn_enemy(_random_enemy_kind())

	# Keep the camera as a sibling of the player and explicitly track global position.
	# Parenting the camera to a custom-drawn actor can make initial canvas transforms
	# harder to diagnose on some editor/runtime combinations.
	gameplay_camera = Camera2D.new()
	gameplay_camera.name = "GameplayCamera"
	gameplay_camera.enabled = true
	gameplay_camera.position_smoothing_enabled = false
	gameplay_camera.limit_left = 0
	gameplay_camera.limit_top = 0
	gameplay_camera.limit_right = int(WORLD_SIZE.x)
	gameplay_camera.limit_bottom = int(WORLD_SIZE.y)
	gameplay_camera.position = player.position
	add_child(gameplay_camera)
	gameplay_camera.make_current()
	gameplay_camera.zoom = Vector2.ONE * _camera_zoom_for_size(get_viewport_rect().size)


func _process(delta: float) -> void:
	# Reassert the gameplay camera each frame so a stale or replaced current camera
	# cannot leave the player and opening enemies outside the visible world.
	if is_instance_valid(gameplay_camera) and is_instance_valid(player):
		gameplay_camera.global_position = player.global_position
		if get_viewport().get_camera_2d() != gameplay_camera:
			gameplay_camera.make_current()
		var desired_zoom := Vector2.ONE * _camera_zoom_for_size(get_viewport_rect().size)
		if not gameplay_camera.zoom.is_equal_approx(desired_zoom):
			gameplay_camera.zoom = desired_zoom

	if active_skill_effect_time > 0.0:
		active_skill_effect_time = maxf(0.0, active_skill_effect_time - delta)
		queue_redraw()
	if state == "playing":
		elapsed_seconds += delta
		active_skill_cooldown = maxf(0.0, active_skill_cooldown - delta)
		player.tick(delta)
		gameplay_camera.global_position = player.global_position
		player.z_index = manor.depth(player.position.y+30.0)
		manor.update_flow(player.position)

		attack_timer -= delta
		if attack_timer <= 0.0:
			_auto_attack()
			attack_timer = player.attack_interval

		_tick_elites()
		spawn_timer -= delta
		if spawn_timer <= 0.0 and _count_live_ordinary_enemies() < _ordinary_enemy_cap():
			_spawn_wave()
			spawn_timer = _spawn_interval()

		if not boss_spawned and elapsed_seconds >= float(get_boss_ui_profile().get("spawn_time", 480.0)):
			boss_spawned = true
			_trim_regular_enemies_for_boss_phase(BOSS_PHASE_ENEMY_CAP)
			spawn_enemy("boss")

		_tick_combat_skills(delta)
		_tick_pending_area_attacks(delta)
		_tick_wood_vines(delta)
		_tick_fire_zones(delta)
		_tick_element_cultivation(delta)
		_tick_enemies(delta)
		_tick_boss_hazards(delta)
		_tick_projectiles(delta)
		ultimate_coordinator.tick(delta)
		_remove_dead_enemies()
		if player.hp<=0 and state!="victory":
			state="game_over"
		if state=="playing":
			altar.tick(delta)
			_tick_heal_pickups(delta)
			if state=="playing":
				_tick_xp_orbs(delta)
		damage_numbers.tick(delta)
		_tick_skill_effects(delta)
		area_depth_vfx_layer.sync()

		if player.hp <= 0.0 and state == "playing":
			state = "game_over"
		if state in ["victory", "game_over"]:
			_clear_boss_hazards()
			ultimate_coordinator.cancel()
			altar.cancel()
			damage_numbers.entries.clear()
			damage_numbers.queue_redraw()

		if state=="playing":
			_maybe_offer_fusion()

	if hud != null:
		hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if state=="fusion_confirm":
			if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_1]:
				_confirm_fusion(fusion_confirmation_token)
			elif event.keycode in [KEY_ESCAPE,KEY_2]:
				_defer_fusion(fusion_confirmation_token)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			if state == "playing":
				state = "paused"
				joystick_touch_id = -1
				player.mobile_move = Vector2.ZERO
			elif state == "paused":
				state = "playing"
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_SHIFT and state == "playing":
			cast_blink()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_SPACE, KEY_Q] and state == "playing":
			cast_active_skill()
			return
		if event.keycode == KEY_E and state == "playing":
			use_heal()
			return
		if event.keycode == KEY_T and state=="playing":
			altar.start()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_1, KEY_R, KEY_2, KEY_3] and state == "playing":
			ultimate_coordinator.cast(2 if event.keycode==KEY_3 else (1 if event.keycode==KEY_2 else 0))
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_R and (state == "game_over" or state == "victory"):
			get_tree().reload_current_scene()
			return
		if state == "level_up" and event.keycode == KEY_F:
			hud.request_card_refresh()
			get_viewport().set_input_as_handled()
			return
		if state == "level_up" and event.keycode >= KEY_1 and event.keycode <= KEY_3:
			hud.request_card_selection(int(event.keycode - KEY_1))
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if state == "fusion_confirm":
			_handle_fusion_button(event.position)
			return
		if state == "level_up":
			if hud.reroll_button_at(event.position):
				hud.request_card_refresh()
			else:
				hud.request_card_selection(hud.card_index_at(event.position))
		elif state == "playing":
			match hud.reference_action_at(event.position):
				"cast":
					cast_active_skill()
				"heal":
					use_heal()
				"blink":
					cast_blink()
				"ultimate":
					ultimate_coordinator.cast(0)
				"ultimate_secondary":
					ultimate_coordinator.cast(1)
				"ultimate_fusion":
					ultimate_coordinator.cast(2)
				"altar":
					altar.start()
				"pause":
					state = "paused"
					joystick_touch_id = -1
					player.mobile_move = Vector2.ZERO
		elif state == "paused":
			if hud.fusion_reopen_at(event.position):
				_open_fusion_confirmation("paused")
			elif hud.overlay_button_at(event.position):
				state = "playing"
			else:
				hud.overlay_inspect(event.position)
		elif state == "game_over" or state == "victory":
			if hud.overlay_button_at(event.position):
				get_tree().reload_current_scene()
			else:
				hud.overlay_inspect(event.position)

	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		if event.index == joystick_touch_id and state == "playing":
			_update_mobile_move(event.position)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	hud.touch_mode = true
	get_viewport().set_input_as_handled()
	if event.pressed:
		if state == "fusion_confirm":
			_handle_fusion_button(event.position)
			return
		if state == "level_up":
			if hud.reroll_button_at(event.position):
				hud.request_card_refresh()
			else:
				hud.request_card_selection(hud.card_index_at(event.position))
			return
		if state == "paused":
			if hud.fusion_reopen_at(event.position):
				_open_fusion_confirmation("paused")
			elif hud.overlay_button_at(event.position):
				state = "playing"
			else:
				hud.overlay_inspect(event.position)
			return
		if state == "game_over" or state == "victory":
			if hud.overlay_button_at(event.position):
				get_tree().reload_current_scene()
			else:
				hud.overlay_inspect(event.position)
			return
		if state != "playing":
			return
		var view := get_viewport_rect().size
		if hud.reference_action_at(event.position) == "altar":
			altar.start()
			return
		if hud.reference_action_at(event.position) == "pause":
			state = "paused"
			joystick_touch_id = -1
			player.mobile_move = Vector2.ZERO
			return
		# Delay a touch action until release so holding shows details without casting
		# or consuming the healing potion.
		if hud.begin_touch_inspect(event.index, event.position):
			return
		if hud._touch_layout(view)["joystick_rect"].has_point(event.position) and joystick_touch_id == -1:
			joystick_touch_id = event.index
			_update_mobile_move(event.position)
	else:
		var released_action: String = hud.end_touch_inspect(event.index, event.position)
		if released_action == "cast":
			cast_active_skill()
		elif released_action == "heal":
			use_heal()
		elif released_action == "blink":
			cast_blink()
		elif released_action == "ultimate":
			ultimate_coordinator.cast(0)
		elif released_action == "ultimate_secondary":
			ultimate_coordinator.cast(1)
		elif released_action == "ultimate_fusion":
			ultimate_coordinator.cast(2)
		if event.index == joystick_touch_id:
			joystick_touch_id = -1
			player.mobile_move = Vector2.ZERO


func _update_mobile_move(screen_position: Vector2) -> void:
	var touch: Dictionary = hud._touch_layout(get_viewport_rect().size)
	var center: Vector2 = touch["joystick_center"]
	var move_radius: float = touch["joystick_move_radius"]
	var offset := screen_position - center
	player.mobile_move = offset.limit_length(move_radius) / maxf(1.0, move_radius)
	if offset.length() < 12.0 * float(touch["scale"]):
		player.mobile_move = Vector2.ZERO


func _camera_zoom_for_size(view_size: Vector2) -> float:
	return clampf(minf(view_size.x / 1280.0, view_size.y / 720.0), 0.5, 1.0)

func _random_enemy_kind() -> String:
	var roll := randf()
	if roll < 0.25:
		return "jumper"
	if roll < 0.36:
		return "armored"
	return "walker"


func _ordinary_enemy_cap() -> int:
	var base: int
	if boss_spawned:
		base=BOSS_PHASE_ENEMY_CAP+(6 if elapsed_seconds>=570.0 else 0)
	elif elapsed_seconds<120.0:
		base=36
	elif elapsed_seconds<300.0:
		base=52
	else:
		base=68
	if altar!=null and altar.active>=0:
		base+=6 if altar.active==0 else 10
	return mini(84,base)


func _spawn_interval() -> float:
	var base: float
	if boss_spawned:
		base=1.25 if elapsed_seconds<570.0 else 1.05
	elif elapsed_seconds<120.0:
		base=1.35
	elif elapsed_seconds<300.0:
		base=0.98
	else:
		base=0.76
	if altar!=null and altar.active>=0:
		base*=0.82 if altar.active==0 else 0.70
	return base


func _count_live_ordinary_enemies() -> int:
	var count := 0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.hp > 0.0 and not enemy.is_boss:
			count += 1
	return count


func _trim_regular_enemies_for_boss_phase(max_count: int) -> void:
	while _count_live_ordinary_enemies() > max_count:
		var farthest = null
		var farthest_distance := -1.0
		for enemy in enemies:
			if not is_instance_valid(enemy) or enemy.hp <= 0.0 or enemy.is_boss or enemy.is_elite:
				continue
			var distance: float = player.position.distance_squared_to(enemy.position)
			if distance > farthest_distance:
				farthest_distance = distance
				farthest = enemy
		if farthest == null:
			break
		enemies.erase(farthest)
		farthest.queue_free()


func _spawn_wave() -> void:
	var amount:=1
	if not boss_spawned and randf()<(0.50 if elapsed_seconds<120 else 0.75):
		amount=2
	if not boss_spawned and elapsed_seconds>=300 and randf()<0.28:
		amount=3
	for i in range(amount):
		if enemies.size() >= MAX_ENEMIES or _count_live_ordinary_enemies() >= _ordinary_enemy_cap():
			break
		spawn_enemy(_random_enemy_kind())


func _live_elites() -> int:
	var count:=0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.hp>0 and enemy.is_elite:
			count+=1
	return count


func _tick_elites() -> void:
	if elite_spawned_count>=ELITE_TIMES.size() or elapsed_seconds<maxf(elite_next_time,ELITE_TIMES[elite_spawned_count]):
		return
	if elapsed_seconds>=float(get_boss_ui_profile().get("spawn_time",480.0)) and elapsed_seconds<555:
		return
	if _live_elites()>=(1 if elapsed_seconds<300 else 2) or _count_live_ordinary_enemies()>=_ordinary_enemy_cap() or enemies.size()>=MAX_ENEMIES:
		return
	var kind:=_random_enemy_kind()
	var affixes: Array[String]=["swift","tough","fury","stout"]
	if kind=="armored":
		affixes.erase("stout")
	if spawn_enemy(kind,affixes.pick_random()):
		elite_spawned_count+=1
		elite_next_time=elapsed_seconds+(38.0 if altar.active==1 else 55.0)
	else:
		elite_next_time=elapsed_seconds+0.8


func spawn_enemy(kind: String = "walker", affix: String = "") -> bool:
	var enemy = ENEMY_SCRIPT.new()
	enemy.setup(kind)
	if not affix.is_empty() and not enemy.make_elite(affix):
		enemy.free()
		return false
	enemy.manor = manor
	var spawn_position: Vector2
	if kind=="boss":
		spawn_position = manor.BOSS_EXIT
		enemy.spawn_grace = 0.8
	else:
		manor.update_flow(player.position)
		var view := get_viewport_rect().size
		var zoom := _camera_zoom_for_size(view)
		var visible_size: Vector2 = view/zoom
		var visible_origin: Vector2 = (player.position-visible_size*0.5).clamp(Vector2.ZERO,(WORLD_SIZE-visible_size).max(Vector2.ZERO))
		spawn_position = manor.spawn_point(player.position,Rect2(visible_origin,visible_size),enemy.collision_radius)
		if not spawn_position.is_finite():
			enemy.free()
			return false
	enemy.position = spawn_position
	enemy.visible = true
	enemy.z_as_relative = false
	enemy.z_index = manor.depth(spawn_position.y+30.0)
	add_child(enemy)
	enemies.append(enemy)
	enemy.damaged.connect(damage_numbers.record)
	return true


func award_merit(amount: int) -> void:
	run_merit+=amount
	account_merit+=amount
	if merit_save_path.is_empty():
		return
	var config:=ConfigFile.new()
	config.set_value("progress","merit",account_merit)
	var result:=config.save(merit_save_path)
	if result!=OK:
		push_warning("Unable to save merit: %s"%result)


func spawn_heal_pickup(at: Vector2) -> void:
	var pickup:=HEAL_PICKUP.new()
	# Rewards must never be trapped in a prop footprint.
	var safe: Vector2=at if manor.is_free(at,3.0) else player.position
	pickup.position=safe
	pickup.z_index=manor.depth(safe.y+10)
	add_child(pickup)
	heal_pickups.append(pickup)
	pickup.update_notice(player.position,heal_charges>=HEAL_CAP)


func _tick_heal_pickups(delta: float) -> void:
	for i in range(heal_pickups.size()-1,-1,-1):
		var pickup=heal_pickups[i]
		pickup.age+=delta
		var collected: bool=heal_charges<HEAL_CAP and pickup.position.distance_to(player.position)<=pickup.PICKUP_RADIUS and manor.clear_path(pickup.position,player.position,1.0)
		if collected or pickup.age>=pickup.LIFE:
			if collected:
				heal_charges+=1
			heal_pickups.remove_at(i)
			pickup.queue_free()
		else:
			pickup.update_notice(player.position,heal_charges>=HEAL_CAP)


func _auto_attack() -> void:
	# Once the boss is within attack range, basic attacks help finish the encounter
	# instead of being swallowed by the nearest crowd member.
	var target = _find_combat_target(player.position, BASIC_ATTACK_RANGE)
	if target == null:
		return

	var projectile = PROJECTILE_SCRIPT.new()
	projectile.setup(target, player.damage)
	projectile.visible = true
	projectile.z_as_relative = false
	projectile.z_index = 490
	var direction: Vector2 = (target.position - player.position).normalized()
	player.trigger_attack(direction)
	projectile.position = player.position + direction * 18.0
	projectile.max_travel_distance = BASIC_PROJECTILE_MAX_RANGE
	add_child(projectile)
	projectiles.append(projectile)
	player.queue_redraw()


func _tick_enemies(delta: float) -> void:
	# Only one ultimate may be active; reuse the existing enemy movement traversal.
	var fire_slot = null
	if ultimate.active and ultimate.element=="fire":
		fire_slot=ultimate
	elif secondary_ultimate.active and secondary_ultimate.element=="fire":
		fire_slot=secondary_ultimate
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0:
			continue
		var separation := _get_separation(enemy)
		enemy.tick(delta, player.position, separation, fire_slot.fire_pull_velocity(enemy) if fire_slot!=null else Vector2.INF)
		if enemy.hp <= 0.0:
			continue
		enemy.z_index = manor.depth(enemy.position.y+30.0) + (1 if enemy.is_boss else 0)
		if enemy.is_boss:
			_queue_boss_redraw()
		if enemy.is_boss and not str(enemy.boss_attack_event).is_empty():
			_resolve_boss_attack(enemy, str(enemy.boss_attack_event))
			enemy.boss_attack_event = ""
		if enemy.is_boss and (enemy.boss_charge_segment_active or enemy.boss_action == "charge"):
			# The complete movement segment is tested, including the final frame
			# that already entered recovery. Never add ordinary contact damage.
			if enemy.boss_charge_segment_active:
				_resolve_boss_charge(enemy)
			continue
		if enemy.is_boss and (enemy.boss_action == "phase_shift" or enemy.spawn_grace>0.0):
			continue
		var collision_distance: float = enemy.collision_radius + player.collision_radius
		if enemy.position.distance_squared_to(player.position) <= collision_distance * collision_distance:
			if enemy.hp <= 0.0:
				continue
			if player.invuln_time <= 0.0:
				var jade_level := 0
				if artifacts.has("body_jade"):
					var jade_data: Dictionary = artifacts["body_jade"]
					jade_level = int(jade_data.get("level", 1))
				var contact_multiplier := maxf(0.65, 1.0 - float(jade_level) * 0.08)
				player.take_damage(enemy.contact_damage * contact_multiplier)
				if player.hp <= 0.0:
					state = "game_over"


func _get_separation(enemy) -> Vector2:
	var result := Vector2.ZERO
	for other in enemies:
		if other == enemy or not is_instance_valid(other) or other.hp <= 0.0:
			continue
		var offset: Vector2 = enemy.position - other.position
		var distance := offset.length()
		var desired_distance := 58.0 if enemy.is_boss or other.is_boss else 36.0
		if distance > 0.001 and distance < desired_distance:
			result += offset.normalized() * ((desired_distance - distance) / desired_distance)
	return result


# Shared invulnerability: a blocked hit must not move or damage the player.
func _boss_hit_player(boss, kind_name: String, center: Vector2) -> bool:
	if player.invuln_time > 0.0 or player.hp <= 0.0:
		return false
	var damage := float(boss.contact_damage) * float(BOSS_COMBAT.DAMAGE[kind_name][BOSS_COMBAT.phase_index(boss.boss_phase)])
	if kind_name == "charge":
		damage *= maxf(0.65, 1.0 - float(_artifact_level("body_jade")) * 0.08)
	player.take_damage(damage)
	var push := float(BOSS_COMBAT.PUSH[kind_name])
	if push > 0.0:
		var direction: Vector2 = player.position - center
		if direction.length_squared() < 0.001:
			direction = boss.boss_charge_direction if kind_name == "charge" else Vector2.UP
		player.position = manor.clip_segment(player.position,(player.position + direction.normalized() * push).clamp(PLAYER_SCRIPT.WORLD_MIN, PLAYER_SCRIPT.WORLD_MAX),player.collision_radius)
	return true


func _resolve_boss_charge(boss) -> void:
	if boss.boss_charge_hit:
		return
	var radius: float = boss.collision_radius + player.collision_radius
	if BOSS_COMBAT.segment_distance_sq(player.position, boss.boss_charge_segment_from, boss.boss_charge_segment_to) <= radius * radius:
		boss.boss_charge_hit = true
		_boss_hit_player(boss, "charge", BOSS_COMBAT.closest_segment_point(player.position, boss.boss_charge_segment_from, boss.boss_charge_segment_to))


func _add_boss_hazard(boss, data: Dictionary) -> void:
	if boss_hazards.size() >= BOSS_COMBAT.MAX_HAZARDS:
		return
	data["owner"] = weakref(boss)
	data["phase"] = int(boss.boss_phase)
	data["age"] = 0.0
	boss_hazards.append(data)


func _resolve_boss_attack(boss, attack_kind: String) -> void:
	match attack_kind:
		"phase_shift":
			_clear_boss_hazards()
		"slam", "zone":
			var center: Vector2 = boss.boss_attack_origin if attack_kind == "slam" else boss.boss_attack_target
			var radius := BOSS_COMBAT.SLAM_RADIUS if attack_kind == "slam" else BOSS_COMBAT.ZONE_RADIUS
			_add_boss_hazard(boss, {"kind": "burst", "style": attack_kind, "position": center, "radius": radius, "duration": 0.48})
			if player.position.distance_squared_to(center) <= radius * radius:
				_boss_hit_player(boss, attack_kind, center)
		"claw":
			var index := BOSS_COMBAT.phase_index(boss.boss_phase)
			for direction in BOSS_COMBAT.claw_directions(boss.boss_attack_direction, boss.boss_phase):
				var origin: Vector2 = boss.boss_attack_origin
				var end := BOSS_COMBAT.ray_end(origin, direction, BOSS_COMBAT.CLAW_RANGE[index])
				_add_boss_hazard(boss, {"kind": "claw", "position": origin, "origin": origin, "end": end, "direction": direction, "speed": BOSS_COMBAT.CLAW_SPEED[index], "radius": BOSS_COMBAT.CLAW_RADIUS})
		"blockade":
			for center in boss.boss_blockade_centers:
				_add_boss_hazard(boss, {"kind": "blockade", "position": center, "radius": BOSS_COMBAT.BLOCKADE_RADIUS, "duration": BOSS_COMBAT.BLOCKADE_DURATION, "tick_timer": 0.0})
	_queue_boss_redraw()


func _tick_boss_hazards(delta: float) -> void:
	if boss_hazards.is_empty():
		return
	for i in range(boss_hazards.size() - 1, -1, -1):
		var hazard: Dictionary = boss_hazards[i]
		var boss = hazard["owner"].get_ref()
		if not is_instance_valid(boss) or boss.hp <= 0.0 or boss.boss_phase != int(hazard["phase"]) or not enemies.has(boss):
			boss_hazards.remove_at(i)
			continue
		hazard["age"] = float(hazard["age"]) + delta
		var expired := false
		match str(hazard["kind"]):
			"claw":
				var previous: Vector2 = hazard["position"]
				var next := previous.move_toward(Vector2(hazard["end"]), float(hazard["speed"]) * delta)
				hazard["position"] = next
				var radius: float = float(hazard["radius"]) + player.collision_radius
				if BOSS_COMBAT.segment_distance_sq(player.position, previous, next) <= radius * radius:
					_boss_hit_player(boss, "claw", next)
					expired = true
				expired = expired or next.distance_squared_to(Vector2(hazard["end"])) < 0.01
			"blockade":
				hazard["tick_timer"] = maxf(0.0, float(hazard["tick_timer"]) - delta)
				if float(hazard["age"]) >= float(hazard["duration"]):
					expired = true
				elif float(hazard["tick_timer"]) <= 0.0 and player.position.distance_squared_to(Vector2(hazard["position"])) <= pow(float(hazard["radius"]), 2):
					if _boss_hit_player(boss, "blockade", hazard["position"]):
						hazard["tick_timer"] = BOSS_COMBAT.BLOCKADE_TICK
			"burst":
				expired = float(hazard["age"]) >= float(hazard["duration"])
		if expired:
			boss_hazards.remove_at(i)
	_queue_boss_redraw()


func _clear_boss_hazards() -> void:
	boss_hazards.clear()
	_queue_boss_redraw()


func _queue_boss_redraw() -> void:
	for layer in [boss_ground_vfx_layer, boss_hit_vfx_layer]:
		if is_instance_valid(layer):
			layer.queue_redraw()


func _tick_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var projectile = projectiles[i]
		projectile.tick(delta, enemies)
		if projectile.impacted and is_instance_valid(projectile.impact_target) and enemies.has(projectile.impact_target):
			_resolve_projectile_hit(projectile)
		if not projectile.alive:
			projectiles.remove_at(i)
			projectile.queue_free()


func _remove_dead_enemies() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy = enemies[i]
		if not is_instance_valid(enemy):
			enemies.remove_at(i)
			continue
		if enemy.hp > 0.0:
			continue
		if enemy.is_boss:
			_clear_boss_hazards()
			state = "victory"
		else:
			kills += 1
			ultimate_coordinator.on_kill()
			var wood_cultivation := _cultivation_level("wood")
			if wood_cultivation > 0:
				var hp_before: float = player.hp
				player.heal(0.45 * float(wood_cultivation))
				if player.hp > hp_before:
					_spawn_cultivation_feedback("wood", player.position, 24.0)
			var xp_value := 1
			if enemy.kind == "jumper":
				xp_value = 2
			elif enemy.kind == "armored":
				xp_value = 3
			if enemy.is_elite:
				elite_kills+=1
				xp_value*=5
				award_merit(3)
				if elite_kills%2==1:
					spawn_heal_pickup(enemy.position)
			_spawn_xp_orb(enemy.position, xp_value)
		enemies.remove_at(i)
		enemy.queue_free()

func _spawn_xp_orb(spawn_position: Vector2, amount: int) -> void:
	var orb = XP_ORB_SCRIPT.new()
	orb.setup(amount)
	orb.visible = true
	orb.z_as_relative = false
	orb.z_index = manor.depth(spawn_position.y)
	orb.manor = manor
	orb.position = spawn_position
	add_child(orb)
	xp_orbs.append(orb)


func _tick_xp_orbs(delta: float) -> void:
	for i in range(xp_orbs.size() - 1, -1, -1):
		var orb = xp_orbs[i]
		if orb.tick(delta, player.position, player.pickup_radius):
			player.gain_xp(orb.value)
			xp_orbs.remove_at(i)
			orb.queue_free()
			_maybe_level_up()
			if state != "playing":
				return


func _maybe_level_up() -> void:
	if player.xp < player.xp_to_next or state != "playing":
		return
	player.xp -= player.xp_to_next
	player.level += 1
	player.xp_to_next = ceili(float(player.xp_to_next) * 1.14 + 1.0)
	_open_upgrade_choices()


func reset_rerolls_for_new_stage() -> void:
	# Call on stage entry in the future chapter system, not on each level-up.
	rerolls_remaining = REROLLS_PER_STAGE
	if hud != null:
		hud.queue_redraw()


func can_reroll_level_cards() -> bool:
	if state != "level_up" or rerolls_remaining <= 0 or level_cards.is_empty():
		return false
	# The forced Lv3 fork cannot be bypassed with refresh.
	for card in level_cards:
		if str(card.get("kind", "")) in ["skill_branch", "branch_required_info", "altar_reward"]:
			return false
	return true


func _level_card_set_signature(cards: Array[Dictionary]) -> String:
	var card_ids: Array[String] = []
	for card in cards:
		card_ids.append(str(card.get("id", "")))
	card_ids.sort()
	return ",".join(card_ids)


func _reroll_level_cards() -> bool:
	if not can_reroll_level_cards():
		return false
	var previous: Array[Dictionary] = level_cards.duplicate(true)
	var previous_signature := _level_card_set_signature(previous)
	# Rebuild using the existing legal pool and mandatory breakthrough guarantees.
	# Do not consume a reroll if no valid alternative can be generated.
	for attempt in range(8):
		_open_upgrade_choices()
		if _level_card_set_signature(level_cards) != previous_signature:
			rerolls_remaining -= 1
			if hud != null:
				hud.queue_redraw()
			return true
	level_cards = previous
	if hud != null:
		hud.queue_redraw()
	return false


func _open_upgrade_choices() -> void:
	level_cards.clear()

	# A Lv3 branch is a real fork in the build. Do not let a relic card bypass it.
	var branchable := _collect_branchable_skills()
	if not branchable.is_empty():
		branchable.shuffle()
		var branch_skill := branchable[0]
		for branch_data in SKILL_BRANCHES.get(branch_skill, []):
			level_cards.append(_branch_card(branch_skill, branch_data))
		level_cards.append(_branch_required_info_card(branch_skill))
		state = "level_up"
		return

	# Lv6 is eligibility, not a guaranteed offer. Breakthrough candidates join
	# the weighted pool with their own rarer weight; original mainline rules stay.
	if not primary_element.is_empty():
		# Once a mainline is chosen, guarantee its matching core relic before random relics.
		var core_artifact_id := str(ELEMENT_DEFS[primary_element]["artifact_id"])
		if _can_acquire_artifact(core_artifact_id):
			level_cards.append(_artifact_card(core_artifact_id, "artifact_acquire"))

		var evolutions := _collect_evolution_candidates()
		if not evolutions.is_empty():
			evolutions.shuffle()
			_append_card_if_new(evolutions[0])

		# First altar material is spent only on an explicit, eligible breakthrough.
		var secondary_cards := _collect_secondary_breakthrough_candidates()
		secondary_cards.shuffle()
		for i in range(mini(2,secondary_cards.size())):
			if level_cards.size()<2:
				_append_card_if_new(secondary_cards[i])
		# Guarantee progress for the selected secondary, but never bypass Lv3.
		if not secondary_element.is_empty():
			var def: Dictionary=ELEMENT_DEFS[secondary_element]
			var sid: String=def["skill_id"]
			var aid: String=def["artifact_id"]
			if _can_acquire_artifact(aid):
				_append_card_if_new(_artifact_card(aid,"artifact_acquire"))
			if skills.has(sid) and int(skills[sid].get("level",0))==4:
				_append_card_if_new(_skill_card(sid,"skill_level"))

	_fill_level_cards(_collect_core_candidates(), _collect_general_candidates(), 3)
	# Never strand a fully capped build with an empty popup. Only when there
	# are no selectable alternatives, offer an eligible breakthrough.
	if level_cards.is_empty():
		var remaining_breakthroughs:=_collect_primary_breakthrough_candidates()
		remaining_breakthroughs.shuffle()
		for card in remaining_breakthroughs:
			_append_card_if_new(card)
			if level_cards.size()>=3:
				break
	state = "level_up"


func _collect_branchable_skills() -> Array[String]:
	var result: Array[String] = []
	for skill_variant in skills.keys():
		var skill_id := str(skill_variant)
		var skill_data: Dictionary = skills[skill_id]
		if int(skill_data.get("level", 1)) == 2 and str(skill_data.get("branch", "")).is_empty():
			result.append(skill_id)
	return result


func _branch_required_info_card(skill_id: String) -> Dictionary:
	var skill_name := str(AUTO_SKILL_DEFS.get(skill_id, {}).get("name", "该技能"))
	return {
		"id": "branch_required_info",
		"kind": "branch_required_info",
		"skill_id": skill_id,
		"name": "必须选择一条分支",
		"desc": "先从前两张卡中选择%s的关键分支；其他强化会在下次升级恢复。" % skill_name,
		"category": "系统提示 · 不可选",
		"icon": skill_id
	}


func _collect_primary_breakthrough_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not primary_element.is_empty() or player == null or player.level < MIN_PRIMARY_BREAKTHROUGH_PLAYER_LEVEL:
		return result
	for skill_variant in skills.keys():
		var skill_id := str(skill_variant)
		if _can_commit_primary(skill_id):
			result.append(_skill_card(skill_id, "skill_level"))
	return result


func _collect_core_candidates() -> Array[Dictionary]:
	var skill_acquisitions: Array[Dictionary] = []
	var skill_upgrades: Array[Dictionary] = []
	var artifact_candidates: Array[Dictionary] = []

	for skill_variant in AUTO_SKILL_DEFS.keys():
		var skill_id := str(skill_variant)
		if skills.has(skill_id):
			var skill_data: Dictionary = skills[skill_id]
			var skill_level := int(skill_data.get("level", 1))
			var branch_pending := skill_level == 2 and str(skill_data.get("branch", "")).is_empty()
			var is_uncommitted_lv3 := primary_element.is_empty() and skill_level >= 3
			if not is_uncommitted_lv3 and skill_level < _skill_level_cap(skill_id) and not branch_pending:
				skill_upgrades.append(_skill_card(skill_id, "skill_level"))
		elif skills.size() < MAX_AUTO_SKILL_SLOTS:
			skill_acquisitions.append(_skill_card(skill_id, "skill_acquire"))

	for artifact_variant in ARTIFACT_DEFS.keys():
		var artifact_id := str(artifact_variant)
		if _can_level_artifact(artifact_id):
			artifact_candidates.append(_artifact_card(artifact_id, "artifact_level"))
		elif _can_acquire_artifact(artifact_id):
			artifact_candidates.append(_artifact_card(artifact_id, "artifact_acquire"))

	var result: Array[Dictionary] = []
	if skills.size() < MAX_AUTO_SKILL_SLOTS and not skill_acquisitions.is_empty():
		skill_acquisitions.shuffle()
		result.append(skill_acquisitions.pop_back())
	elif not skill_upgrades.is_empty():
		skill_upgrades.shuffle()
		result.append(skill_upgrades.pop_back())
	elif not artifact_candidates.is_empty():
		artifact_candidates.shuffle()
		result.append(artifact_candidates.pop_back())

	for card in skill_acquisitions:
		result.append(card)
	for card in skill_upgrades:
		result.append(card)
	for card in artifact_candidates:
		result.append(card)
	# Independently roll each eligible breakthrough into this offer. Weighting
	# alone would still guarantee it when the player owns a single Lv3 skill.
	var breakthroughs := _collect_primary_breakthrough_candidates()
	for card in breakthroughs:
		if randf()<PRIMARY_BREAKTHROUGH_OFFER_CHANCE:
			result.append(card)

	for cultivation_card in _collect_element_cultivation_candidates():
		result.append(cultivation_card)

	if active_skill_level < 3 and (randf() < 0.28 or result.is_empty()):
		result.append(_active_skill_card())
	return result


func _collect_general_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for upgrade_variant in GENERAL_UPGRADE_DEFS.keys():
		var upgrade_id := str(upgrade_variant)
		if int(general_upgrade_levels.get(upgrade_id, 0)) < 3:
			result.append(_general_card(upgrade_id))
	return result


func _collect_evolution_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if primary_element.is_empty():
		return result
	for element_variant in ELEMENT_DEFS.keys():
		var element_id := str(element_variant)
		if not _is_specialized(element_id):
			continue
		var definition: Dictionary = ELEMENT_DEFS[element_id]
		var skill_id := str(definition["skill_id"])
		var artifact_id := str(definition["artifact_id"])
		if not skills.has(skill_id) or _artifact_level(artifact_id)<=0:
			continue
		var skill_data: Dictionary = skills[skill_id]
		if int(skill_data.get("level", 1)) < 5 or not _valid_skill_branch(skill_id,str(skill_data.get("branch",""))) or not str(skill_data.get("evolved", "")).is_empty():
			continue
		var evolution_id := str(definition["evolution_id"])
		result.append({
			"id": "evolve_" + evolution_id,
			"kind": "skill_evolution",
			"skill_id": skill_id,
			"element_id": element_id,
			"artifact_id": artifact_id,
			"evolution_id": evolution_id,
			"name": str(definition["evolution_name"]),
			"desc": str(definition["evolution_desc"]),
			"category": "辅修最终进化" if element_id==secondary_element else "专属法宝进化",
			"icon": evolution_id
		})
	return result


func _element_for_skill(skill_id: String) -> String:
	for element_variant in ELEMENT_DEFS.keys():
		var element_id := str(element_variant)
		if str(ELEMENT_DEFS[element_id].get("skill_id", "")) == skill_id:
			return element_id
	return ""


func _element_name(element_id: String) -> String:
	return str(ELEMENT_DEFS.get(element_id, {}).get("name", "未知"))


func _element_for_artifact(artifact_id: String) -> String:
	for element_variant in ELEMENT_DEFS.keys():
		var element_id := str(element_variant)
		if str(ELEMENT_DEFS[element_id].get("artifact_id", "")) == artifact_id:
			return element_id
	return ""


# Every current relic is paired to one of the six equipped automatic arts.
func _artifact_matches_owned_skill(artifact_id: String) -> bool:
	var element_id := _element_for_artifact(artifact_id)
	return ARTIFACT_DEFS.has(artifact_id) and not element_id.is_empty() and skills.has(str(ELEMENT_DEFS[element_id]["skill_id"]))


func _is_specialized(element_id: String) -> bool:
	return not element_id.is_empty() and (element_id==primary_element or element_id==secondary_element)


func _valid_skill_branch(skill_id: String, branch_id: String) -> bool:
	for branch in SKILL_BRANCHES.get(skill_id,[]):
		if str(branch["id"])==branch_id:
			return true
	return false


func _has_complete_evolution(element_id: String) -> bool:
	if not ELEMENT_DEFS.has(element_id):
		return false
	var def: Dictionary=ELEMENT_DEFS[element_id]
	var sid: String=def["skill_id"]
	var data: Dictionary=skills.get(sid,{})
	return int(data.get("level",0))>=5 and _valid_skill_branch(sid,str(data.get("branch",""))) and str(data.get("evolved",""))==str(def["evolution_id"]) and _artifact_level(def["artifact_id"])>0


func _can_commit_secondary(skill_id: String) -> bool:
	if not secondary_element.is_empty() or not _has_complete_evolution(primary_element) or altar==null or not altar.completed[0] or int(altar.materials.get(SECONDARY_MATERIAL,0))<=0:
		return false
	var id:=_element_for_skill(skill_id)
	if id.is_empty() or id==primary_element or not skills.has(skill_id):
		return false
	var data: Dictionary=skills[skill_id]
	var aid: String=ELEMENT_DEFS[id]["artifact_id"]
	return int(data.get("level",0))==3 and _valid_skill_branch(skill_id,str(data.get("branch",""))) and str(data.get("evolved","")).is_empty() and (_artifact_level(aid)>0 or (not artifacts.has(aid) and artifacts.size()<_artifact_slot_cap()))


func _collect_secondary_breakthrough_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for sid in AUTO_SKILL_DEFS:
		if not _can_commit_secondary(sid):
			continue
		var id:=_element_for_skill(sid)
		var branch: String=skills[sid]["branch"]
		result.append({"id":"secondary_"+id,"kind":"secondary_breakthrough","skill_id":sid,"element_id":id,"name":"辅修突破 · %s系"%_element_name(id),"desc":"消耗合道残印，术法升至 Lv4；可升 Lv5 并进化，解锁第二奥义。","category":"辅修突破","icon":sid+"_"+branch})
	return result


func _can_acquire_artifact(artifact_id: String) -> bool:
	if primary_element.is_empty() or not _artifact_matches_owned_skill(artifact_id) or artifacts.has(artifact_id) or artifacts.size()>=_artifact_slot_cap():
		return false
	# Do not allow an unrelated relic to consume the last slot promised to
	# the selected secondary. Existing relics are never replaced.
	if not secondary_element.is_empty():
		var required: String=ELEMENT_DEFS[secondary_element]["artifact_id"]
		if artifact_id!=required and not artifacts.has(required) and artifacts.size()>=_artifact_slot_cap()-1:
			return false
	return true


func _can_level_artifact(artifact_id: String) -> bool:
	return not primary_element.is_empty() and _artifact_matches_owned_skill(artifact_id) and artifacts.has(artifact_id) and _artifact_level(artifact_id) < 3


func _can_commit_primary(skill_id: String) -> bool:
	if not primary_element.is_empty() or player == null or player.level < MIN_PRIMARY_BREAKTHROUGH_PLAYER_LEVEL or not skills.has(skill_id):
		return false
	var skill_data: Dictionary = skills[skill_id]
	return int(skill_data.get("level", 1)) == 3 and not str(skill_data.get("branch", "")).is_empty() and not _element_for_skill(skill_id).is_empty()


func _can_level_skill(skill_id: String) -> bool:
	if not skills.has(skill_id):
		return false
	var data: Dictionary=skills[skill_id]
	var level:=int(data.get("level",0))
	if level<1 or level>=_skill_level_cap(skill_id) or level==2:
		return false
	if primary_element.is_empty() and level>=3:
		return _can_commit_primary(skill_id)
	return true


func _skill_level_cap(skill_id: String) -> int:
	if primary_element.is_empty():
		return 4 if player != null and player.level >= MIN_PRIMARY_BREAKTHROUGH_PLAYER_LEVEL else 3
	return 5 if _is_specialized(_element_for_skill(skill_id)) else 3


func _element_cultivation_cap(element_id: String) -> int:
	if primary_element.is_empty():
		return 0
	return 3 if _is_specialized(element_id) else 1


func _artifact_slot_cap() -> int:
	return MAX_ARTIFACT_SLOTS if not primary_element.is_empty() else MAX_ARTIFACT_SLOTS - 1


func _cultivation_level(element_id: String) -> int:
	return int(element_cultivation_levels.get(element_id, 0))


func _collect_element_cultivation_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if primary_element.is_empty():
		return result
	for element_variant in ELEMENT_DEFS.keys():
		var element_id := str(element_variant)
		var definition: Dictionary = ELEMENT_DEFS[element_id]
		if not skills.has(str(definition["skill_id"])):
			continue
		if _cultivation_level(element_id) < _element_cultivation_cap(element_id):
			result.append(_element_cultivation_card(element_id))
	return result


func _element_cultivation_card(element_id: String) -> Dictionary:
	var definition: Dictionary = ELEMENT_DEFS[element_id]
	var next_level := _cultivation_level(element_id) + 1
	var description := str(definition["cultivation_desc"])
	if primary_element.is_empty():
		description += "；此项不会锁定主修，主修突破需角色达到 Lv6"
	elif _is_specialized(element_id):
		description += "；主修专精效果" if element_id==primary_element else "；辅修专精效果"
	else:
		description += "；兼修仅可提升一次"
	return {
		"id": "cultivation_" + element_id,
		"kind": "element_cultivation",
		"element_id": element_id,
		"target_id": element_id,
		"name": "%s系修炼 · %s Lv%d" % [_element_name(element_id), str(definition["cultivation_name"]), next_level],
		"desc": description,
		"category": "元素修炼",
		"icon": str(definition["icon"])
	}


func _skill_card(skill_id: String, card_kind: String) -> Dictionary:
	var definition: Dictionary = AUTO_SKILL_DEFS[skill_id]
	var card_name := str(definition["name"])
	var description := str(definition["desc"])
	var card_id := "acquire_" + skill_id
	var icon_id := skill_id
	if card_kind == "skill_level":
		var current_data: Dictionary = skills[skill_id]
		var branch := str(current_data.get("branch", ""))
		if not branch.is_empty():
			icon_id = "%s_%s" % [skill_id, branch]
		var current_level := int(current_data.get("level", 1))
		var element_id := _element_for_skill(skill_id)
		card_id = "upgrade_" + skill_id
		if primary_element.is_empty() and current_level >= 3:
			if _can_commit_primary(skill_id):
				card_name = "立道突破 · %s Lv4" % str(definition["name"])
				description = "角色已达 Lv%d，确定%s系为本局主修；该系可升至 Lv5，未获辅修的其他元素最高 Lv3。" % [player.level, _element_name(element_id)]
			else:
				card_name = "立道未开 · %s" % str(definition["name"])
				description = "角色达到 Lv%d 后，才可将此技能突破至 Lv4 并确定主修方向。" % MIN_PRIMARY_BREAKTHROUGH_PLAYER_LEVEL
		else:
			card_name += "精进 · Lv%d" % (current_level + 1)
			description = str(definition["upgrade_desc"])
			if _is_specialized(element_id) and current_level == 4:
				description += "；Lv5 后需配合专属法宝才能最终进化"
	return {"id": card_id, "kind": card_kind, "skill_id": skill_id, "name": card_name, "desc": description, "category": "攻击技能" if card_kind == "skill_acquire" else ("立道突破" if card_name.begins_with("立道突破") else "技能精进"), "icon": icon_id}


func _branch_card(skill_id: String, branch_data: Dictionary) -> Dictionary:
	return {
		"id": "branch_%s_%s" % [skill_id, str(branch_data["id"])],
		"kind": "skill_branch",
		"skill_id": skill_id,
		"branch_id": str(branch_data["id"]),
		"name": "%s · %s" % [str(AUTO_SKILL_DEFS[skill_id]["name"]), str(branch_data["name"])],
		"desc": str(branch_data["desc"]),
		"category": "Lv3 关键分支",
		"icon": "%s_%s" % [skill_id, str(branch_data["id"])]
	}


func _artifact_category(artifact_id: String) -> String:
	if primary_element.is_empty():
		return "被动法器"
	var id:=_element_for_artifact(artifact_id)
	return "主修法器" if id==primary_element else ("辅修法器" if id==secondary_element else "兼修法器")


func _artifact_description(artifact_id: String) -> String:
	var description := str(ARTIFACT_DEFS[artifact_id]["desc"])
	var artifact_element := _element_for_artifact(artifact_id)
	# Only the matching primary relic has an evolution function; other relics
	# are valid passive upgrades, not locked evolution choices.
	if _is_specialized(artifact_element):
		var element: Dictionary = ELEMENT_DEFS[artifact_element]
		var skill_data: Dictionary = skills.get(str(element["skill_id"]), {})
		if str(skill_data.get("evolved", "")).is_empty():
			description += "；%s Lv5 后可进化为%s" % ["主修" if artifact_element==primary_element else "辅修",str(element["evolution_name"])]
	return description


func _artifact_card(artifact_id: String, card_kind: String) -> Dictionary:
	var definition: Dictionary = ARTIFACT_DEFS[artifact_id]
	var card_name := str(definition["name"])
	var description := _artifact_description(artifact_id)
	var card_id := "acquire_" + artifact_id
	if card_kind == "artifact_level":
		var current_data: Dictionary = artifacts[artifact_id]
		card_id = "upgrade_" + artifact_id
		card_name += " · Lv%d" % (int(current_data.get("level", 1)) + 1)
		# Its level only changes the passive effect; no new evolution unlock.
		description = str(definition["desc"])
	return {"id": card_id, "kind": card_kind, "artifact_id": artifact_id, "name": card_name, "desc": description, "category": _artifact_category(artifact_id), "icon": str(definition["icon"])}


func _general_card(upgrade_id: String) -> Dictionary:
	var definition: Dictionary = GENERAL_UPGRADE_DEFS[upgrade_id]
	var next_level := int(general_upgrade_levels.get(upgrade_id, 0)) + 1
	return {"id": "general_" + upgrade_id, "kind": "general_upgrade", "target_id": upgrade_id, "name": "%s · Lv%d" % [str(definition["name"]), next_level], "desc": str(definition["desc"]), "category": "通用强化", "icon": str(definition["icon"])}


func _active_skill_card() -> Dictionary:
	return {"id": "active_skill_upgrade", "kind": "active_skill_upgrade", "name": "镇尸诀精进 · Lv%d" % (active_skill_level + 1), "desc": "道术范围与伤害提高，冷却略微缩短", "category": "主动道术", "icon": "control_art"}


func _fill_level_cards(core: Array[Dictionary], general: Array[Dictionary], desired_count: int) -> void:
	if level_cards.size() >= desired_count:
		return

	var acquisitions: Array[Dictionary] = []
	var preferred: Array[Dictionary] = []
	for card in core:
		if str(card.get("kind", "")) == "skill_acquire":
			acquisitions.append(card)
		else:
			preferred.append(card)
	acquisitions.shuffle()
	preferred.shuffle()
	general.shuffle()

	# The first level-up always teaches a real attack skill. After that, new
	# skills become progressively less common so a build can mature.
	if skills.is_empty() and level_cards.is_empty() and not acquisitions.is_empty():
		_append_card_if_new(acquisitions.pop_back())

	var acquisition_chance := 0.68 if skills.size() < 2 else (0.28 if skills.size() < MAX_AUTO_SKILL_SLOTS else 0.0)
	if level_cards.size() < desired_count and not acquisitions.is_empty() and not _has_new_skill_acquisition() and randf() < acquisition_chance:
		_append_card_if_new(acquisitions.pop_back())

	while level_cards.size() < desired_count:
		var candidates: Array[Dictionary] = []
		for card in preferred:
			candidates.append(card)
		if not _has_general_card():
			for card in general:
				candidates.append(card)
		if candidates.is_empty():
			if not acquisitions.is_empty() and _count_skill_acquisition_cards() < 2:
				_append_card_if_new(acquisitions.pop_back())
				continue
			break

		var selected := _take_weighted_upgrade(candidates)
		if selected.is_empty():
			break
		var selected_id := str(selected.get("id", ""))
		if str(selected.get("kind", "")) == "general_upgrade":
			for i in range(general.size() - 1, -1, -1):
				if str(general[i].get("id", "")) == selected_id:
					general.remove_at(i)
					break
		else:
			for i in range(preferred.size() - 1, -1, -1):
				if str(preferred[i].get("id", "")) == selected_id:
					preferred.remove_at(i)
					break
		_append_card_if_new(selected)


func _count_skill_acquisition_cards() -> int:
	var count := 0
	for card in level_cards:
		if str(card.get("kind", "")) == "skill_acquire":
			count += 1
	return count


func _has_new_skill_acquisition() -> bool:
	for card in level_cards:
		if str(card.get("kind", "")) == "skill_acquire":
			return true
	return false


func _upgrade_weight(card: Dictionary) -> float:
	match str(card.get("kind", "")):
		"skill_level":
			return 2.2 if str(card.get("category",""))=="立道突破" else 5.0
		"element_cultivation":
			return 2.6
		"artifact_level":
			return 3.8
		"artifact_acquire":
			return 2.7
		"active_skill_upgrade":
			return 1.2
		"general_upgrade":
			return 0.85
		_:
			return 1.0


func _take_weighted_upgrade(candidates: Array[Dictionary]) -> Dictionary:
	var total_weight := 0.0
	for card in candidates:
		total_weight += _upgrade_weight(card)
	if total_weight <= 0.0:
		return {}
	var roll := randf() * total_weight
	for card in candidates:
		roll -= _upgrade_weight(card)
		if roll <= 0.0:
			return card
	return candidates.back()


func _append_card_if_new(card: Dictionary) -> void:
	var card_id := str(card.get("id", ""))
	for existing in level_cards:
		if str(existing.get("id", "")) == card_id:
			return
	level_cards.append(card)


func _has_general_card() -> bool:
	for card in level_cards:
		if str(card.get("kind", "")) == "general_upgrade":
			return true
	return false


func _can_select_upgrade(index: int) -> bool:
	if state != "level_up" or index < 0 or index >= level_cards.size():
		return false
	var upgrade: Dictionary = level_cards[index]
	var kind := str(upgrade.get("kind", ""))
	var artifact_id := str(upgrade.get("artifact_id", ""))
	if kind == "altar_reward":
		return altar.reward_pending>=0
	if kind == "branch_required_info":
		return false
	if kind == "skill_level":
		var sid:=str(upgrade.get("skill_id",""))
		return _can_level_skill(sid)
	if kind == "secondary_breakthrough":
		var sid:=str(upgrade.get("skill_id",""))
		return _can_commit_secondary(sid) and str(upgrade.get("element_id",""))==_element_for_skill(sid)
	if kind == "skill_evolution":
		for card in _collect_evolution_candidates():
			if card["id"]==upgrade.get("id") and card["skill_id"]==upgrade.get("skill_id") and card["element_id"]==upgrade.get("element_id") and card["artifact_id"]==upgrade.get("artifact_id") and card["evolution_id"]==upgrade.get("evolution_id"):
				return true
		return false
	if kind == "artifact_acquire" and not _can_acquire_artifact(artifact_id):
		return false
	if kind == "artifact_level" and not _can_level_artifact(artifact_id):
		return false
	return true


func _select_upgrade(index: int) -> void:
	if not _can_select_upgrade(index):
		return
	if level_cards[index].get("kind")=="altar_reward":
		if not altar.claim(level_cards[index]):
			return
	else:
		_apply_upgrade(level_cards[index])
	state = "playing"
	_maybe_level_up()
	_maybe_offer_fusion()


# Legal recipe is independent of which specialization was chosen first.
func fusion_eligible_id() -> String:
	if state in ["victory","game_over"] or player.hp<=0 or not fusion_ultimate.recipe_id.is_empty():
		return ""
	if not altar.completed[1] or int(altar.materials.get(FUSION_MATERIAL,0))<=0:
		return ""
	var id:=FUSION_RECIPES.pair_id(primary_element,secondary_element)
	if id.is_empty() or not _has_complete_evolution(primary_element) or not _has_complete_evolution(secondary_element):
		return ""
	if ultimate.element!=primary_element or secondary_ultimate.element!=secondary_element or not fusion_ultimate.ensure_production_runtime(id):
		return ""
	return id

func _maybe_offer_fusion() -> bool:
	if state!="playing" or fusion_offer_seen or player.xp>=player.xp_to_next:
		return false
	return _open_fusion_confirmation("playing")

func _open_fusion_confirmation(previous: String) -> bool:
	if state!=previous or previous not in ["playing","paused"] or altar.reward_pending>=0 or ultimate_coordinator.blocked(null):
		return false
	var id:=fusion_eligible_id()
	if id.is_empty():
		return false
	fusion_confirmation_id=id
	fusion_confirmation_token+=1
	fusion_offer_seen=true
	fusion_return_state=previous
	state="fusion_confirm"
	joystick_touch_id=-1
	player.mobile_move=Vector2.ZERO
	hud.cancel_touch_inspect()
	return true

func _confirm_fusion(token: int) -> bool:
	if state!="fusion_confirm" or token!=fusion_confirmation_token:
		return false
	var id:=fusion_eligible_id()
	if id.is_empty() or id!=fusion_confirmation_id or altar.reward_pending>=0 or ultimate_coordinator.blocked(null):
		return false
	if not fusion_ultimate.commit_unlock(id,token):
		return false
	_close_fusion_confirmation()
	return true

func _defer_fusion(token: int) -> bool:
	if state!="fusion_confirm" or token!=fusion_confirmation_token:
		return false
	_close_fusion_confirmation()
	return true

func _close_fusion_confirmation() -> void:
	state=fusion_return_state
	fusion_confirmation_id=""
	fusion_confirmation_token+=1
	hud.cancel_touch_inspect()

func _handle_fusion_button(at: Vector2) -> void:
	match hud.fusion_button_at(at):
		"confirm": _confirm_fusion(fusion_confirmation_token)
		"defer": _defer_fusion(fusion_confirmation_token)


func _apply_upgrade(upgrade: Dictionary) -> void:
	var kind := str(upgrade.get("kind", ""))
	var skill_id := str(upgrade.get("skill_id", ""))
	var artifact_id := str(upgrade.get("artifact_id", ""))
	match kind:
		"skill_acquire":
			if not AUTO_SKILL_DEFS.has(skill_id) or skills.has(skill_id) or skills.size() >= MAX_AUTO_SKILL_SLOTS:
				return
			skills[skill_id] = {"level": 1, "branch": "", "evolved": ""}
			skill_cooldowns[skill_id] = 0.0
		"skill_level":
			if not _can_level_skill(skill_id):
				return
			var skill_data: Dictionary = skills[skill_id]
			var current_level := int(skill_data.get("level", 1))
			if current_level >= _skill_level_cap(skill_id):
				return
			if primary_element.is_empty() and current_level >= 3:
				if not _can_commit_primary(skill_id):
					return
				primary_element = _element_for_skill(skill_id)
				if primary_element.is_empty():
					return
			var level_cap := _skill_level_cap(skill_id)
			if current_level >= level_cap:
				return
			skill_data["level"] = current_level + 1
			skills[skill_id] = skill_data
		"secondary_breakthrough":
			var id:=_element_for_skill(skill_id)
			if not _can_commit_secondary(skill_id) or str(upgrade.get("element_id",""))!=id:
				return
			secondary_element=id
			altar.materials[SECONDARY_MATERIAL]=int(altar.materials[SECONDARY_MATERIAL])-1
			if int(altar.materials[SECONDARY_MATERIAL])<=0:
				altar.materials.erase(SECONDARY_MATERIAL)
			skills[skill_id]["level"]=4
		"skill_branch":
			if not skills.has(skill_id):
				return
			var branch_skill: Dictionary = skills[skill_id]
			if int(branch_skill.get("level", 1)) != 2 or not str(branch_skill.get("branch", "")).is_empty():
				return
			var branch_id := str(upgrade.get("branch_id", ""))
			var valid_branch := false
			for branch_option in SKILL_BRANCHES.get(skill_id, []):
				if str(branch_option.get("id", "")) == branch_id:
					valid_branch = true
					break
			if not valid_branch:
				return
			branch_skill["level"] = 3
			branch_skill["branch"] = branch_id
			skills[skill_id] = branch_skill
		"skill_evolution":
			var element_id := str(upgrade.get("element_id", ""))
			var evolution_id := str(upgrade.get("evolution_id", ""))
			if not _is_specialized(element_id) or not ELEMENT_DEFS.has(element_id) or not skills.has(skill_id) or _artifact_level(artifact_id)<=0:
				return
			var evolution_skill: Dictionary = skills[skill_id]
			var element_definition: Dictionary = ELEMENT_DEFS[element_id]
			if str(element_definition.get("skill_id", "")) != skill_id or str(element_definition.get("artifact_id", "")) != artifact_id or str(element_definition.get("evolution_id", "")) != evolution_id:
				return
			if int(evolution_skill.get("level", 1)) < 5 or not _valid_skill_branch(skill_id,str(evolution_skill.get("branch",""))) or not str(evolution_skill.get("evolved", "")).is_empty():
				return
			evolution_skill["evolved"] = evolution_id
			skills[skill_id] = evolution_skill
			_retire_base_skill(skill_id)
			ultimate.sync_unlock()
			secondary_ultimate.sync_unlock()
			# The evolution transaction is not another basic attack animation.
			_spawn_skill_effect("cultivation_"+element_id, player.position, 26.0, 0.28)
		"artifact_acquire":
			if not _can_acquire_artifact(artifact_id):
				return
			artifacts[artifact_id] = {"level": 1}
		"artifact_level":
			if not _can_level_artifact(artifact_id):
				return
			var artifact_data: Dictionary = artifacts[artifact_id]
			var current_artifact_level := int(artifact_data.get("level", 1))
			artifact_data["level"] = current_artifact_level + 1
			artifacts[artifact_id] = artifact_data
		"element_cultivation":
			var element_id := str(upgrade.get("element_id", ""))
			if primary_element.is_empty() or not ELEMENT_DEFS.has(element_id):
				return
			var element_definition: Dictionary = ELEMENT_DEFS[element_id]
			if not skills.has(str(element_definition.get("skill_id", ""))):
				return
			var current_cultivation := _cultivation_level(element_id)
			var cultivation_cap := _element_cultivation_cap(element_id)
			if current_cultivation >= cultivation_cap:
				return
			element_cultivation_levels[element_id] = current_cultivation + 1
			var effect_kind := str(element_definition.get("effect", "hit"))
			_spawn_skill_effect(effect_kind, player.position, 58.0, 0.42)
		"general_upgrade":
			var general_id := str(upgrade.get("target_id", ""))
			if not GENERAL_UPGRADE_DEFS.has(general_id):
				return
			var current_general_level := int(general_upgrade_levels.get(general_id, 0))
			if current_general_level >= 3:
				return
			var new_level := current_general_level + 1
			general_upgrade_levels[general_id] = new_level
			match general_id:
				"swift_step":
					player.move_speed *= 1.08
				"spirit_gain":
					player.xp_gain_multiplier += 0.15
				"spirit_sense":
					player.pickup_radius *= 1.25
				"vitality":
					player.max_hp += 20.0
					player.heal(20.0)
		"active_skill_upgrade":
			if active_skill_level >= 3:
				return
			active_skill_level += 1
			active_skill_base_cooldown = maxf(8.0, active_skill_base_cooldown * 0.92)


# An evolution replaces the basic cast. Retire only its outstanding work;
# other schools, generic talismans, and already-applied status timers are untouched.
func _retire_base_skill(skill_id: String) -> void:
	for i in range(projectiles.size()-1,-1,-1):
		var projectile=projectiles[i]
		if is_instance_valid(projectile) and projectile.skill_id==skill_id:
			projectile.queue_free()
			projectiles.remove_at(i)
	var retired_effects: Array[String]=[]
	match skill_id:
		"fire_talisman":
			for i in range(fire_zones.size()-1,-1,-1):
				if not bool(fire_zones[i].get("evolved_visual",false)):
					fire_zones.remove_at(i)
			retired_effects.assign(["fire"])
		"water_array":
			retired_effects.assign(["water","water_splash","water_field"])
		"copper_coin_sword":
			retired_effects.assign(["metal_impact","metal_chain","slash"])
		"peachwood_sword":
			for i in range(wood_vines.size()-1,-1,-1):
				if not bool(wood_vines[i].get("evolved",false)):
					wood_vines.remove_at(i)
			retired_effects.assign(["wood"])
			_queue_wood_redraw()
		"earth_formation":
			for i in range(pending_area_attacks.size()-1,-1,-1):
				if not bool(pending_area_attacks[i].get("evolved",false)):
					pending_area_attacks.remove_at(i)
			retired_effects.assign(["earth","earth_telegraph","earth_spike","earth_hits"])
		"thunder_talisman":
			retired_effects.assign(["lightning","lightning_chain"])
	for i in range(skill_effects.size()-1,-1,-1):
		if str(skill_effects[i].get("kind","")) in retired_effects:
			skill_effects.remove_at(i)
	_queue_element_vfx_redraw()
	if is_instance_valid(area_depth_vfx_layer):
		area_depth_vfx_layer.sync()
	queue_redraw()


func _artifact_level(artifact_id: String) -> int:
	if not artifacts.has(artifact_id):
		return 0
	var data: Dictionary = artifacts[artifact_id]
	return int(data.get("level", 1))


func _spawn_cultivation_feedback(element_id: String, center: Vector2, radius: float = 26.0) -> void:
	if _cultivation_level(element_id) <= 0:
		return
	_spawn_skill_effect("cultivation_" + element_id, center, radius, 0.28)



func _tick_element_cultivation(delta: float) -> void:
	var water_level := _cultivation_level("water")
	if water_level <= 0 or player == null:
		water_recovery_accumulator = 0.0
		return
	water_recovery_accumulator += delta
	while water_recovery_accumulator >= 1.0:
		water_recovery_accumulator -= 1.0
		var hp_before: float = player.hp
		player.heal(0.35 * float(water_level))
		if player.hp > hp_before:
			_spawn_cultivation_feedback("water", player.position, 26.0)

func _skill_damage(skill_id: String, base_damage: float) -> float:
	var skill_data: Dictionary = skills.get(skill_id, {})
	var skill_level := int(skill_data.get("level", 1))
	var multiplier := 1.0 + float(skill_level - 1) * 0.18
	if skill_id == "copper_coin_sword":
		multiplier *= 1.0 + 0.08 * float(_cultivation_level("metal"))
	if _artifact_level("talisman_scroll") > 0 and skill_id == "fire_talisman":
		multiplier *= 1.0 + 0.12 * float(_artifact_level("talisman_scroll"))
	if _artifact_level("thunder_seal") > 0 and skill_id == "thunder_talisman":
		multiplier *= 1.0 + 0.15 * float(_artifact_level("thunder_seal"))
	if _artifact_level("cold_relic") > 0 and skill_id == "water_array":
		multiplier *= 1.0 + 0.12 * float(_artifact_level("cold_relic"))
	if _artifact_level("sword_manual") > 0 and skill_id == "copper_coin_sword":
		multiplier *= 1.0 + 0.12 * float(_artifact_level("sword_manual"))
	if _artifact_level("formation_manual") > 0 and skill_id == "earth_formation":
		multiplier *= 1.0 + 0.12 * float(_artifact_level("formation_manual"))
	var evolved := str(skill_data.get("evolved", ""))
	if not evolved.is_empty():
		multiplier *= 1.3
	return base_damage * multiplier


func _skill_cooldown(skill_id: String, base_cooldown: float) -> float:
	var skill_data: Dictionary = skills.get(skill_id, {})
	var skill_level := int(skill_data.get("level", 1))
	return maxf(0.82, base_cooldown * (1.0 - float(skill_level - 1) * 0.035))


func _find_nearest_enemy(origin: Vector2, max_distance: float, excluded: Array = []):
	var nearest = null
	var best_distance := max_distance
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0 or excluded.has(enemy):
			continue
		var distance: float = origin.distance_to(enemy.position)
		if distance < best_distance:
			best_distance = distance
			nearest = enemy
	return nearest


func _find_combat_target(origin: Vector2, max_distance: float, excluded: Array = []):
	var boss = get_boss()
	if boss != null and is_instance_valid(boss) and boss.hp > 0.0 and not excluded.has(boss):
		if origin.distance_to(boss.position) <= max_distance:
			return boss
	return _find_nearest_enemy(origin, max_distance, excluded)


func _find_nearest_targets(origin: Vector2, max_distance: float, limit: int) -> Array:
	var targets: Array = []
	while targets.size() < limit:
		var target = _find_combat_target(origin, max_distance, targets)
		if target == null:
			break
		targets.append(target)
	return targets


func _find_nearest_chain_target(origin: Vector2, max_hop_distance: float, excluded: Array = []):
	var nearest = null
	var best_distance := max_hop_distance
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0 or excluded.has(enemy):
			continue
		if player.position.distance_to(enemy.position) > MAX_CHAIN_DISTANCE_FROM_PLAYER:
			continue
		var distance: float = origin.distance_to(enemy.position)
		if distance < best_distance:
			best_distance = distance
			nearest = enemy
	return nearest


func _spawn_skill_projectile(target, skill_id: String, damage: float):
	var projectile = PROJECTILE_SCRIPT.new()
	projectile.setup(target, damage, skill_id)
	projectile.visible = true
	projectile.z_as_relative = false
	projectile.z_index = 490
	var direction: Vector2 = (target.position - player.position).normalized()
	player.facing = direction
	projectile.position = player.position + direction * 18.0
	if skill_id in ["copper_coin_sword", "fire_talisman", "water_array"] and direction.length_squared() > 0.001:
		projectile.rotation = direction.angle() + PI * 0.5
	projectile.max_travel_distance = AUTO_SKILL_PROJECTILE_MAX_RANGE
	add_child(projectile)
	projectiles.append(projectile)
	player.queue_redraw()
	return projectile

func _tick_combat_skills(delta: float) -> void:
	for skill_variant in skills.keys():
		var skill_id := str(skill_variant)
		skill_cooldowns[skill_id] = maxf(0.0, float(skill_cooldowns.get(skill_id, 0.0)) - delta)
		if float(skill_cooldowns[skill_id]) > 0.0:
			continue
		var target = _find_combat_target(player.position, AUTO_SKILL_RANGE)
		if target == null:
			skill_cooldowns[skill_id] = 0.25
			continue
		_cast_auto_skill(skill_id, target)


func _cast_auto_skill(skill_id: String, target) -> void:
	if not is_instance_valid(target) or target.hp <= 0.0:
		return
	if player.position.distance_to(target.position) > AUTO_SKILL_RANGE:
		return
	var skill_data: Dictionary = skills[skill_id]
	var skill_level := int(skill_data.get("level", 1))
	var branch := str(skill_data.get("branch", ""))
	var evolved := str(skill_data.get("evolved", ""))
	var definition: Dictionary = AUTO_SKILL_DEFS[skill_id]
	var damage := _skill_damage(skill_id, float(definition["damage"]))
	var cooldown := _skill_cooldown(skill_id, float(definition["cooldown"]))
	var cast_direction: Vector2 = (target.position - player.position).normalized()
	player.trigger_cast(cast_direction, PLAYER_SCRIPT.CAST_DURATION, PLAYER_SCRIPT.cast_element_for_skill(skill_id))
	match skill_id:
		"fire_talisman":
			var target_count := 2 if branch == "spread" else 1
			var targets := _find_nearest_targets(player.position, AUTO_SKILL_RANGE, target_count)
			for i in range(targets.size()):
				var fireball = _spawn_skill_projectile(targets[i], skill_id, damage * (0.78 if i > 0 else 1.0))
				fireball.splash_radius = 46.0 + float(skill_level - 1) * 2.0
				fireball.splash_damage_ratio = 0.38
			if branch == "spread":
				cooldown *= 1.12
		"thunder_talisman":
			if branch == "heaven":
				damage *= 1.8
				cooldown *= 1.38
			_cast_thunder_strike(target, damage, branch, evolved)
		"copper_coin_sword":
			var sword = _spawn_skill_projectile(target, skill_id, damage)
			if branch == "pierce":
				sword.behavior = "pierce"
				sword.pierce_remaining = 2
				sword.lifetime = 0.8
			elif branch == "return":
				sword.behavior = "return"
				sword.return_damage_multiplier = 0.55
				sword.lifetime = 1.4
		"peachwood_sword":
			_cast_wood_vines(target, damage, skill_level, branch, evolved == "greenwood_guardian")
		"water_array":
			var water_radius := 76.0 + float(skill_level) * 9.0
			var slow_duration := WATER_BASE_SLOW_DURATION + float(skill_level - 1) * 0.12
			if branch == "tide":
				water_radius += 34.0
			if branch == "cold":
				slow_duration *= 1.7
			var cold_relic_level := _artifact_level("cold_relic")
			if cold_relic_level > 0:
				slow_duration *= 1.0 + float(cold_relic_level) * 0.12
			if evolved == "ice_array":
				water_radius += 12.0
				slow_duration = ICE_FIELD_SLOW_DURATION
			var water_orb = _spawn_skill_projectile(target, skill_id, damage)
			water_orb.splash_radius = water_radius
			water_orb.slow_duration = slow_duration
			water_orb.applies_wet = true
			water_orb.applies_freeze = evolved == "ice_array"
		"earth_formation":
			var earth_cultivation := _cultivation_level("earth")
			var earth_radius := (66.0 + float(skill_level) * 8.0) * (1.0 + 0.06 * float(earth_cultivation))
			var knockback := 8.0 * float(earth_cultivation)
			if branch == "mountain":
				earth_radius += 16.0
				knockback += 22.0
			if branch == "earthspike":
				damage *= 1.6
			if evolved == "earth_seal":
				earth_radius += 30.0
				damage *= 1.25
				knockback += 12.0
			_schedule_area_attack(target.position, earth_radius, damage, knockback, evolved == "earth_seal", branch)
	skill_cooldowns[skill_id] = cooldown

# Legacy skill/branch/evolution IDs remain stable for cards and old saves.
# Only the wood combat implementation and public names change.
func _cast_wood_vines(target, damage: float, level: int, branch: String, evolved: bool) -> void:
	var targets: Array = [target]
	var count := 4 if evolved else 1
	if branch == "chase":
		count += 1
	while targets.size() < count:
		var next_target = null
		var best := 190.0 if evolved else SECONDARY_CHASE_RANGE
		for candidate in enemies:
			if not is_instance_valid(candidate) or candidate.hp <= 0.0 or targets.has(candidate):
				continue
			if player.position.distance_to(candidate.position) > AUTO_SKILL_RANGE:
				continue
			var distance: float = target.position.distance_to(candidate.position)
			if distance < best:
				best = distance
				next_target = candidate
		if next_target == null:
			break
		targets.append(next_target)
	var direction: Vector2 = (target.position - player.position).normalized()
	var cast_origin: Vector2 = player.position + direction * 28.0 + Vector2(0, 22)
	for i in range(targets.size()):
		if wood_vines.size() >= WOOD_VFX_SCRIPT.MAX_VINES:
			break
		var enemy = targets[i]
		var size: Vector2 = enemy._sprite_draw_size_for_kind(enemy.kind)
		var foot: Vector2 = enemy.position + Vector2(0, size.y * 0.4)
		var strength := damage * (1.0 if i == 0 else (0.65 if evolved else 0.58))
		if branch == "guardian":
			strength *= 1.25
		var grow := WOOD_VFX_SCRIPT.GROW_TIME
		var bound := 0.34 if enemy.is_boss else minf(0.92, 0.60 + float(level - 1) * 0.055)
		wood_vines.append({"target": weakref(enemy), "cast_origin": cast_origin + (direction.orthogonal() * 34.0 if i >= 2 else Vector2.ZERO), "foot": foot, "size": size,
			"age": -WOOD_VFX_SCRIPT.WINDUP_TIME - 0.055 * float(i), "grow": grow, "bound": bound, "damage": strength,
			"drain": branch == "guardian", "evolved": evolved, "hit": false, "pulse": false,
			"fade": 0.0, "seed": float(i) * 2.17 + direction.angle()})
	if evolved and _artifact_level("body_jade") > 0:
		_spawn_skill_effect("body_jade", player.position, 28.0, 0.34)
	_queue_wood_redraw()

func _queue_wood_redraw() -> void:
	for layer in [wood_ground_vfx_layer, wood_bind_vfx_layer]:
		if is_instance_valid(layer):
			layer.queue_redraw()

func _wood_damage(enemy, amount: float, drain: bool) -> void:
	var hp_before: float = enemy.hp
	enemy.take_damage(amount)
	if drain and hp_before > enemy.hp:
		var player_hp: float = player.hp
		player.heal(minf(1.5, (hp_before - enemy.hp) * 0.09))
		if player.hp > player_hp:
			_spawn_cultivation_feedback("wood", player.position, 22.0)

func _tick_wood_vines(delta: float) -> void:
	if wood_vines.is_empty():
		return
	for i in range(wood_vines.size() - 1, -1, -1):
		var vine: Dictionary = wood_vines[i]
		var enemy = vine["target"].get_ref()
		var age := float(vine["age"]) + delta
		var grow := float(vine["grow"])
		var bound := float(vine["bound"])
		if float(vine["fade"]) > 0.0:
			vine["fade"] = float(vine["fade"]) + delta
		elif not is_instance_valid(enemy) or enemy.hp <= 0.0 or not enemies.has(enemy) or (not bool(vine["hit"]) and Vector2(vine["cast_origin"]).distance_to(enemy.position) > AUTO_SKILL_PROJECTILE_MAX_RANGE):
			vine["fade"] = maxf(0.001, delta)
		else:
			vine["age"] = age
			var size: Vector2 = vine["size"]
			vine["foot"] = enemy.position + Vector2(0, size.y * 0.4)
			if age >= grow and not bool(vine["hit"]):
				vine["hit"] = true
				_wood_damage(enemy, float(vine["damage"]) * 0.75, bool(vine["drain"]))
				if enemy.hp > 0.0:
					enemy.apply_wood_bind(bound)
			if age >= grow + bound * 0.55 and bool(vine["hit"]) and not bool(vine["pulse"]):
				vine["pulse"] = true
				if enemy.hp > 0.0:
					_wood_damage(enemy, float(vine["damage"]) * 0.25, bool(vine["drain"]))
			if age >= grow + bound or enemy.hp <= 0.0:
				vine["fade"] = maxf(0.001, age - grow - bound)
		if float(vine["fade"]) >= WOOD_VFX_SCRIPT.FADE_TIME:
			wood_vines.remove_at(i)
	_queue_wood_redraw()


func _first_enemy_on_segment(start_position: Vector2, end_position: Vector2):
	var segment := end_position - start_position
	var segment_length_squared := segment.length_squared()
	if segment_length_squared < 0.001:
		return null
	var first_target = null
	var first_progress := 2.0
	for candidate in enemies:
		if not is_instance_valid(candidate) or candidate.hp <= 0.0:
			continue
		var progress := clampf((candidate.position - start_position).dot(segment) / segment_length_squared, 0.0, 1.0)
		var closest_point: Vector2 = start_position + segment * progress
		var hit_radius := float(candidate.collision_radius) + 3.0
		if closest_point.distance_squared_to(candidate.position) <= hit_radius * hit_radius and progress < first_progress:
			first_target = candidate
			first_progress = progress
	return first_target


func _cast_thunder_strike(target, damage: float, branch: String, evolved: String) -> void:
	var strike_target = _first_enemy_on_segment(player.position, target.position)
	if strike_target == null:
		strike_target = target
	if not is_instance_valid(strike_target) or not enemies.has(strike_target):
		return
	var was_wet: bool = strike_target.wet_timer > 0.0
	strike_target.take_damage(damage * (1.35 if was_wet else 1.0))
	if was_wet:
		strike_target.wet_timer = 0.0
	var direction: Vector2 = (strike_target.position - player.position).normalized()
	var hand_origin: Vector2 = player.cast_hand_world_position(direction)
	# The actual hit is still resolved instantly against the original target.
	# Only the visual origin moves from the caster to the sky.
	_spawn_thunder_contact(strike_target, evolved == "five_thunder", true, 0.0, 48.0 if evolved == "five_thunder" else (45.0 if branch == "heaven" else 38.0))
	if evolved == "five_thunder":
		if _artifact_level("thunder_seal") > 0:
			_spawn_skill_effect("thunder_seal", hand_origin, 24.0, 0.32)
	if _cultivation_level("thunder") > 0:
		_spawn_cultivation_feedback("thunder", strike_target.position, 26.0)
	var chain_count := 0
	if branch == "chain":
		chain_count = 3
	if evolved == "five_thunder":
		chain_count = 4
	if was_wet:
		chain_count += 1
	if branch == "heaven" and evolved != "five_thunder":
		chain_count = 0
	var chain_multiplier := 0.58 * (1.0 + 0.1 * float(_cultivation_level("thunder")))
	_apply_chain_damage(strike_target, damage * chain_multiplier, chain_count, "five_thunder" if evolved == "five_thunder" else "lightning")

func _schedule_area_attack(center: Vector2, radius: float, damage: float, knockback: float, evolved: bool = false, visual_branch: String = "") -> void:
	if pending_area_attacks.size() >= 24:
		pending_area_attacks.remove_at(0)
	pending_area_attacks.append({
		"position": center,
		"radius": radius,
		"damage": damage,
		"knockback": knockback,
		"timer": 0.18,
		"evolved": evolved,
		"visual_branch": visual_branch
	})
	_spawn_skill_effect("earth_telegraph", center, radius, EARTH_THUNDER_VFX_SCRIPT.EARTH_WARNING_DURATION)


func _tick_pending_area_attacks(delta: float) -> void:
	for i in range(pending_area_attacks.size() - 1, -1, -1):
		var attack: Dictionary = pending_area_attacks[i]
		attack["timer"] = float(attack.get("timer", 0.0)) - delta
		if float(attack["timer"]) <= 0.0:
			var center: Vector2 = attack.get("position", Vector2.ZERO)
			var radius := float(attack.get("radius", 70.0))
			var damage := float(attack.get("damage", 0.0))
			var knockback := float(attack.get("knockback", 0.0))
			var evolved := bool(attack.get("evolved", false))
			_apply_area_damage(center, radius, damage, "earth", 0.0, false, knockback, not evolved)
			_spawn_skill_effect("earth_seal" if evolved else "earth_spike", center, radius, 0.38)
			skill_effects.back()["visual_branch"] = str(attack.get("visual_branch", ""))
			if evolved and _artifact_level("formation_manual") > 0:
				_spawn_skill_effect("formation_seal", center, radius * 0.78, 0.32)
			if _cultivation_level("earth") > 0:
				_spawn_cultivation_feedback("earth", center, minf(30.0, radius * 0.42))
			pending_area_attacks.remove_at(i)
		else:
			pending_area_attacks[i] = attack

func _apply_area_damage(center: Vector2, radius: float, damage: float, effect_kind: String, slow_duration: float = 0.0, apply_wet: bool = false, knockback: float = 0.0, spawn_base_impact: bool = true, slow_multiplier: float = 0.68, water_contacts: Variant = null) -> void:
	var earth_contacts := PackedVector2Array()
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0:
			continue
		if enemy.position.distance_to(center) > radius:
			continue
		if water_contacts != null and water_contacts.size() < MAX_WATER_FIELD_CONTACTS:
			water_contacts[enemy.get_instance_id()] = true
		var hp_before: float = enemy.hp
		enemy.take_damage(damage)
		if effect_kind == "earth" and enemy.hp < hp_before and earth_contacts.size() < EARTH_THUNDER_VFX_SCRIPT.MAX_EARTH_HIT_SPRITES:
			earth_contacts.append(_metal_hit_center(enemy))
		if slow_duration > 0.0:
			enemy.apply_slow(slow_duration, slow_multiplier)
		if apply_wet:
			if enemy.burn_timer > 0.0:
				enemy.burn_timer = 0.0
				enemy.burn_dps = 0.0
				enemy.take_damage(damage * 0.25)
				_spawn_skill_effect("steam", enemy.position, 30.0, 0.24)
			enemy.apply_wet(3.2)
		# An attack's advertised geometry cannot be displaced by a player earth hit.
		# Idle/recovery still permit existing knockback and damage.
		if knockback > 0.0 and (not enemy.is_boss or enemy.boss_action in ["idle", "recovery"]):
			var push_direction: Vector2 = enemy.position - center
			if push_direction.length_squared() < 0.001:
				push_direction = enemy.position - player.position
			if push_direction.length_squared() < 0.001:
				push_direction = Vector2.UP
			enemy.position = manor.clip_segment(enemy.position,(enemy.position + push_direction.normalized() * knockback * enemy.knockback_multiplier).clamp(manor.MIN_POS,manor.MAX_POS),enemy.collision_radius)
	if spawn_base_impact:
		_spawn_skill_effect(effect_kind, center, radius, 0.48)
		if effect_kind == "steam":
			skill_effects.back()["area_center"] = center
	if not earth_contacts.is_empty():
		_spawn_skill_effect("earth_hits", center, radius, EARTH_THUNDER_VFX_SCRIPT.EARTH_HIT_DURATION)
		skill_effects.back()["points"] = earth_contacts


func _resolve_projectile_hit(projectile) -> void:
	var target = projectile.impact_target
	if not is_instance_valid(target) or not enemies.has(target):
		return
	var skill_id := str(projectile.skill_id)
	var damage := float(projectile.damage)
	var skill_data: Dictionary = skills.get(skill_id, {})
	var branch := str(skill_data.get("branch", ""))
	var evolved := str(skill_data.get("evolved", ""))
	if skill_id == "copper_coin_sword" and projectile.impact_is_return:
		target.take_damage(damage * float(projectile.return_damage_multiplier))
		_spawn_skill_effect("slash", _metal_hit_center(target), 24.0, METAL_VFX_SCRIPT.IMPACT_DURATION, projectile.rotation - PI * 0.5 + 0.55)
		return
	match skill_id:
		"fire_talisman":
			var splash_radius := float(projectile.splash_radius) if float(projectile.splash_radius) > 0.0 else 46.0
			target.take_damage(damage)
			var target_was_wet: bool = target.wet_timer > 0.0
			if target_was_wet:
				target.wet_timer = 0.0
				_apply_area_damage(target.position, splash_radius, damage * 0.35, "steam")
				_spawn_skill_effect("steam", target.position, splash_radius, 0.28)
			else:
				for splash_target in enemies:
					if not is_instance_valid(splash_target) or splash_target.hp <= 0.0 or splash_target == target:
						continue
					if splash_target.position.distance_to(target.position) <= splash_radius:
						splash_target.take_damage(damage * float(projectile.splash_damage_ratio))
				if evolved != "heavenfire_array":
					_spawn_skill_effect("fire", _metal_hit_center(target), splash_radius, 0.3)
					skill_effects.back()["area_center"] = target.position
				if branch == "flame":
					target.apply_burn(2.8 + 0.2 * float(_cultivation_level("fire")), 2.8 + float(skill_data.get("level", 1)) * 0.55 + 0.35 * float(_cultivation_level("fire")))
				else:
					target.apply_burn(1.35 + 0.15 * float(_cultivation_level("fire")), 1.7 + 0.3 * float(_cultivation_level("fire")))
			if evolved == "heavenfire_array":
				_spawn_fire_zone(target.position, int(skill_data.get("level", 5)), true)
				_spawn_skill_effect("heavenfire_impact", _metal_hit_center(target), splash_radius, 0.36)
				if _artifact_level("talisman_scroll") > 0:
					_spawn_skill_effect("talisman_seal", target.position, splash_radius * 0.72, 0.32)
			if _cultivation_level("fire") > 0:
				_spawn_cultivation_feedback("fire", target.position, 24.0)
		"water_array":
			var splash_radius := float(projectile.splash_radius) if float(projectile.splash_radius) > 0.0 else 85.0
			var frozen := bool(projectile.applies_freeze)
			var slow_duration := float(projectile.slow_duration) if float(projectile.slow_duration) > 0.0 else (ICE_FIELD_SLOW_DURATION if frozen else WATER_BASE_SLOW_DURATION)
			var water_contacts: Dictionary = {}
			_apply_area_damage(target.position, splash_radius, damage, "water_splash", slow_duration, bool(projectile.applies_wet), 0.0, false, ICE_FIELD_SLOW_MULTIPLIER if frozen else WATER_BASE_SLOW_MULTIPLIER, water_contacts)
			if frozen:
				for splash_target in enemies:
					if not is_instance_valid(splash_target) or splash_target.hp <= 0.0:
						continue
					if splash_target.position.distance_to(target.position) <= splash_radius:
						splash_target.apply_freeze(ICE_FIELD_FREEZE_DURATION)
				if _artifact_level("cold_relic") > 0:
					_spawn_skill_effect("cold_relic", target.position, splash_radius * 0.68, 0.34)
			if _cultivation_level("water") > 0:
				_spawn_cultivation_feedback("water", target.position, 24.0)
			# Both fields share their gameplay lifetime with the visual. Initial contacts
			# already received their status; later entrants receive it once per cast.
			_spawn_skill_effect("ice_field" if frozen else "water_field", target.position, splash_radius, ICE_FIELD_VISUAL_DURATION if frozen else WATER_FIELD_VISUAL_DURATION)
			var field: Dictionary = skill_effects.back()
			field["water_slow_duration"] = slow_duration
			field["water_contacts"] = water_contacts
			field["water_scan_timer"] = WATER_FIELD_SCAN_INTERVAL
		"copper_coin_sword":
			var hit_damage := damage
			if branch == "pierce" and int(projectile.pierce_hit_count) > 1:
				hit_damage *= float(projectile.pierce_damage_multiplier)
			target.take_damage(hit_damage)
			if evolved != "golden_sword_array":
				_spawn_skill_effect("metal_impact", _metal_hit_center(target), 25.0, METAL_VFX_SCRIPT.IMPACT_DURATION, projectile.rotation - PI * 0.5 - 0.5)
			if branch == "return":
				projectile.begin_return(player)
			if evolved == "golden_sword_array":
				_apply_chain_damage(target, damage * 0.42, 2, "metal")
				_spawn_skill_effect("golden_sword_array", _metal_hit_center(target), 38.0, METAL_VFX_SCRIPT.EVOLVED_DURATION, projectile.rotation - PI * 0.5)
				if _artifact_level("sword_manual") > 0:
					_spawn_skill_effect("sword_manual", target.position, 42.0, 0.3)
			if _cultivation_level("metal") > 0:
				_spawn_cultivation_feedback("metal", target.position, 24.0)
		_:
			target.take_damage(damage)
			_spawn_skill_effect("hit", target.position, 18.0, 0.16)

func _apply_chain_damage(origin_enemy, damage: float, max_targets: int, chain_style: String = "lightning") -> void:
	if max_targets <= 0 or not is_instance_valid(origin_enemy):
		return
	var hit_targets: Array = [origin_enemy]
	for i in range(max_targets):
		var next_target = _find_nearest_chain_target(origin_enemy.position, CHAIN_HOP_RANGE, hit_targets)
		if next_target == null:
			break
		next_target.take_damage(damage)
		hit_targets.append(next_target)
		if chain_style == "metal":
			_spawn_chain_effect(origin_enemy.position, next_target.position, 0.2, "metal_chain")
			_spawn_skill_effect("slash", _metal_hit_center(next_target), 26.0, METAL_VFX_SCRIPT.IMPACT_DURATION, (next_target.position - origin_enemy.position).angle() - 0.5)
		else:
			var evolved := chain_style == "five_thunder"
			var strike_delay := EARTH_THUNDER_VFX_SCRIPT.EVOLVED_STAGGER * float(i + 1) if evolved else EARTH_THUNDER_VFX_SCRIPT.CHAIN_START + EARTH_THUNDER_VFX_SCRIPT.CHAIN_STAGGER * float(i)
			# Evolved lightning descends onto each already-resolved chain target.
			# Delay is presentation only, never another damage or target-selection step.
			_spawn_thunder_contact(next_target, evolved, evolved, strike_delay, 38.0 if evolved else 28.0)
			var arc_delay := strike_delay + EARTH_THUNDER_VFX_SCRIPT.STRIKE_CONTACT_TIME if evolved else strike_delay
			_spawn_chain_effect(_metal_hit_center(origin_enemy), _metal_hit_center(next_target), 0.20, "lightning_chain", arc_delay)
			skill_effects.back()["source_ref"] = weakref(origin_enemy)
			skill_effects.back()["target_ref"] = weakref(next_target)

# Visual-only sky strike and two impact layers share the actual resolved recipient.
func _spawn_thunder_contact(target, evolved: bool, sky: bool, visual_delay: float, radius: float) -> void:
	var body := _metal_hit_center(target)
	var body_size: Vector2 = target._sprite_draw_size_for_kind(target.kind)
	var height := clampf(body_size.y * (3.7 if evolved else 3.4), 180.0, 320.0)
	_spawn_skill_effect("five_thunder" if evolved else "lightning", body, radius, 0.36 if sky else 0.24, 0.0, visual_delay)
	var effect: Dictionary = skill_effects.back()
	effect["sky_strike"] = sky
	effect["target_ref"] = weakref(target)
	effect["body_size"] = body_size
	effect["ground_position"] = target.position + Vector2(0.0, body_size.y * 0.4)
	effect["sky_height"] = height
	effect["from"] = body - Vector2(0.0, height)
	effect["to"] = body

# Visual contact tracks the airborne jumper's visible body without moving the collision.
func _metal_hit_center(target) -> Vector2:
	return target.position - Vector2(0.0, target.hop_height if target.kind == "jumper" else 0.0)


func _spawn_skill_effect(effect_kind: String, center: Vector2, radius: float, duration: float, slash_angle: float = 0.0, visual_delay: float = 0.0) -> void:
	# Cap transient particles so dense late-game combat cannot grow the effect list without bound.
	if skill_effects.size() >= 80:
		skill_effects.remove_at(0)
	skill_effects.append({"kind": effect_kind, "position": center, "radius": radius, "time": duration + visual_delay, "duration": duration + visual_delay, "angle": slash_angle, "delay": visual_delay})
	queue_redraw()
	_queue_element_vfx_redraw()


func _spawn_chain_effect(start_position: Vector2, end_position: Vector2, duration: float = 0.26, effect_kind: String = "lightning_chain", visual_delay: float = 0.0) -> void:
	if skill_effects.size() >= 80:
		skill_effects.remove_at(0)
	skill_effects.append({
		"kind": effect_kind,
		"position": start_position,
		"from": start_position,
		"to": end_position,
		"radius": start_position.distance_to(end_position),
		"time": duration + visual_delay,
		"duration": duration + visual_delay,
		"delay": visual_delay
	})
	queue_redraw()
	_queue_element_vfx_redraw()

func _tick_fire_zones(delta: float) -> void:
	var had_fire_zones := not fire_zones.is_empty()
	var fire_evolved:=str(skills.get("fire_talisman",{}).get("evolved",""))=="heavenfire_array"
	if skills.has("fire_talisman") and not fire_evolved:
		fire_zone_timer -= delta
		if fire_zone_timer <= 0.0:
			var target = _find_combat_target(player.position, AUTO_SKILL_RANGE)
			if target != null:
				var skill_data: Dictionary = skills["fire_talisman"]
				var level := int(skill_data.get("level", 1))
				_spawn_fire_zone(target.position, level, false)
				fire_zone_timer = maxf(3.8, 5.0 - float(level - 1) * 0.22 - 0.08 * float(_cultivation_level("fire")))
			else:
				fire_zone_timer = 0.6

	for i in range(fire_zones.size() - 1, -1, -1):
		var zone: Dictionary = fire_zones[i]
		if fire_evolved and not bool(zone.get("evolved_visual",false)):
			fire_zones.remove_at(i)
			continue
		zone["time"] = float(zone.get("time", 0.0)) - delta
		zone["tick_timer"] = float(zone.get("tick_timer", 0.0)) - delta
		if float(zone["time"]) <= 0.0:
			fire_zones.remove_at(i)
			continue
		if float(zone["tick_timer"]) <= 0.0:
			var center: Vector2 = zone.get("position", Vector2.ZERO)
			var radius := float(zone.get("radius", 78.0))
			var tick_damage := float(zone.get("damage", 3.0))
			for enemy in enemies:
				if not is_instance_valid(enemy) or enemy.hp <= 0.0:
					continue
				if enemy.position.distance_to(center) <= radius:
					enemy.take_damage(tick_damage)
					enemy.apply_burn(0.7, tick_damage * 0.3)
			zone["tick_timer"] = 0.5
		fire_zones[i] = zone
	if had_fire_zones or not fire_zones.is_empty():
		queue_redraw()
		if is_instance_valid(fire_water_hit_vfx_layer):
			fire_water_hit_vfx_layer.queue_redraw()


func _spawn_fire_zone(center: Vector2, skill_level: int, evolved_burst: bool = false) -> void:
	var cultivation_level := _cultivation_level("fire")
	var radius := 78.0 + float(skill_level - 1) * 7.0 + float(cultivation_level) * 3.0
	var duration := 3.0 + float(cultivation_level) * 0.28
	var damage := 2.8 + float(skill_level) * 0.9 + float(cultivation_level) * 0.45
	if evolved_burst:
		radius += 14.0
		duration += 0.7
		damage += 1.0
	var visual_seed := hash(center) ^ int(elapsed_seconds * 1000.0) ^ (1 if evolved_burst else 0)
	fire_zones.append({
		"position": center,
		"radius": radius,
		"time": duration,
		"duration": duration,
		"tick_timer": 0.25,
		"damage": damage,
		"evolved_visual": evolved_burst,
		"visual_seed": visual_seed
	})
	if fire_zones.size() > 4:
		fire_zones.remove_at(0)
	if not evolved_burst:
		_spawn_skill_effect("fire", center, 34.0, 0.36)


# Status-only entry checks share the visual dictionary, so expiry, eviction,
# evolution retirement and scene teardown remove the gameplay area as well.
func _tick_water_field_contacts(effect: Dictionary, delta: float) -> void:
	if state != "playing" or not effect.has("water_contacts"):
		return
	var timer := float(effect["water_scan_timer"]) - delta
	effect["water_scan_timer"] = timer
	if timer > 0.0:
		return
	# No catch-up loop on a long frame: one bounded scan suffices.
	effect["water_scan_timer"] = WATER_FIELD_SCAN_INTERVAL
	var contacts: Dictionary = effect["water_contacts"]
	if contacts.size() >= MAX_WATER_FIELD_CONTACTS:
		for id in contacts.keys():
			if not is_instance_id_valid(id):
				contacts.erase(id)
	var center: Vector2 = effect["position"]
	var radius_squared := pow(float(effect["radius"]), 2.0)
	var frozen := str(effect["kind"]) == "ice_field"
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0:
			continue
		var id: int = enemy.get_instance_id()
		if contacts.has(id) or enemy.position.distance_squared_to(center) > radius_squared:
			continue
		if contacts.size() >= MAX_WATER_FIELD_CONTACTS:
			break
		contacts[id] = true
		enemy.apply_slow(float(effect["water_slow_duration"]), ICE_FIELD_SLOW_MULTIPLIER if frozen else WATER_BASE_SLOW_MULTIPLIER)
		if frozen:
			enemy.apply_freeze(ICE_FIELD_FREEZE_DURATION)


func _tick_skill_effects(delta: float) -> void:
	var had_effects := not skill_effects.is_empty()
	for i in range(skill_effects.size() - 1, -1, -1):
		var effect: Dictionary = skill_effects[i]
		effect["time"] = float(effect.get("time", 0.0)) - delta
		if float(effect["time"]) <= 0.0:
			skill_effects.remove_at(i)
		else:
			if str(effect.get("kind", "")) in ["water_field", "ice_field"]:
				_tick_water_field_contacts(effect, delta)
			skill_effects[i] = effect
	if had_effects or not skill_effects.is_empty():
		queue_redraw()
		_queue_element_vfx_redraw()


func _queue_element_vfx_redraw() -> void:
	if is_instance_valid(fire_water_ground_vfx_layer):
		fire_water_ground_vfx_layer.sync_water_fields()
	for layer in [metal_vfx_layer, earth_ground_vfx_layer, earth_thunder_hit_vfx_layer, fire_water_ground_vfx_layer, fire_water_hit_vfx_layer]:
		if is_instance_valid(layer):
			layer.queue_redraw()


func _draw_skill_effects() -> void:
	for effect in skill_effects:
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var duration := maxf(0.01, float(effect.get("duration", 0.4)))
		var life := clampf(float(effect.get("time", 0.0)) / duration, 0.0, 1.0)
		var progress := 1.0 - life
		var area_radius := float(effect.get("radius", 32.0))
		var radius := area_radius * (0.82 + progress * 0.18)
		var kind := str(effect.get("kind", ""))
		match kind:
			"hit":
				draw_circle(center, radius * (0.25 + progress * 0.45), Color(1.0, 0.88, 0.62, life * 0.35))
				draw_arc(center, radius * (0.35 + progress * 0.55), 0.0, TAU, 24, Color(1.0, 0.78, 0.45, life * 0.75), 1.6)
			"wood":
				_draw_cultivation_feedback(center, minf(radius, 28.0), life, "wood")
			"metal_chain":
				var chain_start: Vector2 = effect.get("from", center)
				var chain_end: Vector2 = effect.get("to", center)
				if kind == "metal_chain":
					draw_line(chain_start, chain_end, Color(0.82, 0.56, 0.19, life * 0.8), 5.0, true)
					draw_line(chain_start, chain_end, Color(1.0, 0.88, 0.53, life), 1.8, true)
			"sword_manual", "body_jade":
				_draw_artifact_sigil(center, radius, life, kind)
			"cultivation_metal", "cultivation_wood":
				_draw_cultivation_feedback(center, radius, life, kind.trim_prefix("cultivation_"))
			"control":
				_draw_support_array(center, area_radius, life, progress)

func _draw_artifact_sigil(center: Vector2, radius: float, life: float, kind: String) -> void:
	var gold := Color(0.9, 0.7, 0.35, life * 0.82)
	var pale := Color(1.0, 0.9, 0.62, life * 0.9)
	draw_circle(center, radius * 0.42, Color(0.5, 0.32, 0.12, life * 0.1))
	draw_arc(center, radius * 0.76, 0.0, TAU, 48, gold, 1.8)
	draw_arc(center, radius * 0.54, 0.0, TAU, 40, Color(0.74, 0.55, 0.27, life * 0.58), 1.1)
	var points := PackedVector2Array()
	for i in range(7):
		var angle := TAU * float(i) / 6.0 - PI * 0.5
		points.append(center + Vector2(cos(angle), sin(angle)) * radius * 0.48)
	draw_polyline(points, gold, 1.2, true)
	match kind:
		"sword_manual":
			draw_line(center + Vector2(-radius * 0.42, radius * 0.28), center + Vector2(radius * 0.38, -radius * 0.4), pale, 3.0, true)
			draw_line(center + Vector2(-radius * 0.1, radius * 0.42), center + Vector2(radius * 0.46, -radius * 0.12), gold, 1.8, true)
		"body_jade":
			draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -radius * 0.42), center + Vector2(radius * 0.28, 0.0), center + Vector2(0.0, radius * 0.42), center + Vector2(-radius * 0.28, 0.0)]), Color(0.3, 0.72, 0.43, life * 0.26))
			draw_polyline(PackedVector2Array([center + Vector2(0.0, -radius * 0.42), center + Vector2(radius * 0.28, 0.0), center + Vector2(0.0, radius * 0.42), center + Vector2(-radius * 0.28, 0.0), center + Vector2(0.0, -radius * 0.42)]), Color(0.67, 0.95, 0.62, life * 0.92), 1.8, true)


func _draw_cultivation_feedback(center: Vector2, radius: float, life: float, element_id: String) -> void:
	match element_id:
		"metal":
			draw_line(center + Vector2(-radius * 0.7, radius * 0.4), center + Vector2(radius * 0.68, -radius * 0.5), Color(1.0, 0.82, 0.42, life * 0.92), 2.4, true)
			draw_line(center + Vector2(-radius * 0.25, radius * 0.7), center + Vector2(radius * 0.45, radius * 0.08), Color(0.86, 0.66, 0.31, life * 0.72), 1.3, true)
		"wood":
			for i in range(3):
				var angle := TAU * float(i) / 3.0 + elapsed_seconds
				var direction := Vector2(cos(angle), sin(angle))
				var tangent := Vector2(-direction.y, direction.x)
				var leaf_center := center + direction * radius * 0.48
				draw_colored_polygon(PackedVector2Array([leaf_center - tangent * 3.0, leaf_center + direction * 7.0, leaf_center + tangent * 3.0]), Color(0.38, 0.86, 0.47, life * 0.84))



func _draw_support_array(center: Vector2, radius: float, life: float, _progress: float) -> void:
	# Calm gold geomancy array used by the general support/control skill, not the earth attack.
	var outer_radius := maxf(0.0, radius - 1.0)
	var gold := Color(0.78, 0.64, 0.39, life * 0.72)
	var pale := Color(0.93, 0.81, 0.55, life * 0.82)
	draw_arc(center, outer_radius, 0.0, TAU, 72, gold, 2.0)
	draw_arc(center, outer_radius * 0.62, 0.0, TAU, 56, Color(0.64, 0.5, 0.29, life * 0.48), 1.3)
	var diamond := PackedVector2Array([center + Vector2(0.0, -outer_radius * 0.56), center + Vector2(outer_radius * 0.56, 0.0), center + Vector2(0.0, outer_radius * 0.56), center + Vector2(-outer_radius * 0.56, 0.0), center + Vector2(0.0, -outer_radius * 0.56)])
	draw_polyline(diamond, gold, 1.7, true)
	var inner_diamond := PackedVector2Array([center + Vector2(0.0, -outer_radius * 0.25), center + Vector2(outer_radius * 0.25, 0.0), center + Vector2(0.0, outer_radius * 0.25), center + Vector2(-outer_radius * 0.25, 0.0), center + Vector2(0.0, -outer_radius * 0.25)])
	draw_polyline(inner_diamond, pale, 1.2, true)
	for i in range(4):
		var angle := TAU * float(i) / 4.0 - PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var mark_center := center + direction * outer_radius * 0.78
		var tangent := Vector2(-direction.y, direction.x)
		draw_colored_polygon(PackedVector2Array([mark_center + direction * 5.0, mark_center + tangent * 2.8, mark_center - direction * 5.0, mark_center - tangent * 2.8]), Color(0.84, 0.69, 0.42, life * 0.62))
	draw_circle(center, maxf(2.0, radius * 0.035), pale)


# Ground VFX are natural painted surfaces rather than rectangular gameplay grids.
func _ground_effect_cells(_effect_kind: String) -> PackedVector2Array:
	return PackedVector2Array()


func _draw_fire_zones() -> void:
	if is_instance_valid(area_depth_vfx_layer):
		area_depth_vfx_layer.sync()


func cast_blink() -> bool:
	if state != "playing" or player == null:
		return false
	return player.try_blink(player.movement_input())


func cast_active_skill() -> void:
	if state != "playing" or active_skill_cooldown > 0.0:
		return
	active_skill_cooldown = active_skill_base_cooldown
	active_skill_effect_time = ACTIVE_SKILL_EFFECT_DURATION
	player.trigger_cast(player.facing, 0.52)
	var skill_level_bonus := float(active_skill_level - 1)
	var skill_radius := ACTIVE_SKILL_RADIUS + skill_level_bonus * 18.0
	var skill_damage := 8.0 + skill_level_bonus * 4.0
	queue_redraw()
	_spawn_skill_effect("control", player.position, skill_radius, ACTIVE_SKILL_EFFECT_DURATION)
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0:
			continue
		if enemy.position.distance_to(player.position) <= skill_radius:
			enemy.apply_slow(2.0 + skill_level_bonus * 0.35, 0.35)
			enemy.take_damage(skill_damage)
			if enemy.is_boss:
				enemy.apply_slow(1.2, 0.72)


func use_heal() -> void:
	if state != "playing" or heal_charges <= 0 or player.hp >= player.max_hp:
		return
	heal_charges -= 1
	player.heal(player.max_hp * 0.3)


func get_boss_ui_profile() -> Dictionary:
	return stage_boss_profile


func get_boss():
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.is_boss:
			return enemy
	return null


func _draw() -> void:
	_draw_skill_effects()


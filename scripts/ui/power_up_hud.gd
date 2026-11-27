class_name PowerUpHUD
extends CanvasLayer

@export var banner_hold_duration: float = 2.4
@export var banner_fade_duration: float = 0.6

@onready var power_up_name_label: Label = $PowerUpNameLabel
@onready var duration_bar: ProgressBar = $DurationBar
@onready var crosshair: Control = $Crosshair
@onready var weapon_panel: PanelContainer = $WeaponPanel
@onready var weapon_label: Label = $WeaponPanel/MarginContainer/WeaponLabel
@onready var build_panel: PanelContainer = $BuildPanel
@onready var build_mode_label: Label = $BuildPanel/MarginContainer/VBoxContainer/HeaderRow/BuildModeLabel
@onready var remaining_builds_label: Label = $BuildPanel/MarginContainer/VBoxContainer/HeaderRow/RemainingBuildsLabel
@onready var wall_slot: PanelContainer = $BuildPanel/MarginContainer/VBoxContainer/OptionsRow/WallSlot
@onready var ramp_slot: PanelContainer = $BuildPanel/MarginContainer/VBoxContainer/OptionsRow/RampSlot
@onready var pyramid_slot: PanelContainer = $BuildPanel/MarginContainer/VBoxContainer/OptionsRow/PyramidSlot

var _banner_timer: float = 0.0
var _banner_active: bool = false
var _selected_slot_style: StyleBoxFlat
var _unselected_slot_style: StyleBoxFlat
var _connected_player: Node = null


func _ready() -> void:
	_create_slot_styles()
	_reset_hud()
	get_tree().node_added.connect(_on_tree_node_added)
	call_deferred("_connect_to_existing_player")


func _process(delta: float) -> void:
	if not _banner_active:
		return

	_banner_timer += delta
	if _banner_timer <= banner_hold_duration:
		power_up_name_label.modulate.a = 1.0
	elif _banner_timer < banner_hold_duration + banner_fade_duration:
		var fade_progress: float = (_banner_timer - banner_hold_duration) / banner_fade_duration
		power_up_name_label.modulate.a = 1.0 - clampf(fade_progress, 0.0, 1.0)
	else:
		_banner_active = false
		power_up_name_label.visible = false
		power_up_name_label.modulate.a = 0.0


func _reset_hud() -> void:
	_banner_active = false
	_banner_timer = 0.0
	power_up_name_label.visible = false
	power_up_name_label.modulate.a = 0.0
	duration_bar.visible = false
	duration_bar.value = 0.0
	build_panel.visible = false
	weapon_panel.visible = false
	crosshair.visible = false


func _create_slot_styles() -> void:
	_selected_slot_style = StyleBoxFlat.new()
	_selected_slot_style.bg_color = Color(0.16, 0.48, 0.68, 0.92)
	_selected_slot_style.border_width_left = 2
	_selected_slot_style.border_width_top = 2
	_selected_slot_style.border_width_right = 2
	_selected_slot_style.border_width_bottom = 2
	_selected_slot_style.border_color = Color(0.45, 0.9, 1.0, 1.0)
	_selected_slot_style.corner_radius_top_left = 6
	_selected_slot_style.corner_radius_top_right = 6
	_selected_slot_style.corner_radius_bottom_right = 6
	_selected_slot_style.corner_radius_bottom_left = 6
	_selected_slot_style.content_margin_left = 6.0
	_selected_slot_style.content_margin_right = 6.0
	_selected_slot_style.content_margin_top = 6.0
	_selected_slot_style.content_margin_bottom = 6.0

	_unselected_slot_style = StyleBoxFlat.new()
	_unselected_slot_style.bg_color = Color(0.12, 0.14, 0.18, 0.82)
	_unselected_slot_style.border_width_left = 1
	_unselected_slot_style.border_width_top = 1
	_unselected_slot_style.border_width_right = 1
	_unselected_slot_style.border_width_bottom = 1
	_unselected_slot_style.border_color = Color(0.35, 0.38, 0.44, 0.7)
	_unselected_slot_style.corner_radius_top_left = 6
	_unselected_slot_style.corner_radius_top_right = 6
	_unselected_slot_style.corner_radius_bottom_right = 6
	_unselected_slot_style.corner_radius_bottom_left = 6
	_unselected_slot_style.content_margin_left = 6.0
	_unselected_slot_style.content_margin_right = 6.0
	_unselected_slot_style.content_margin_top = 6.0
	_unselected_slot_style.content_margin_bottom = 6.0


func _connect_to_existing_player() -> void:
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node != null:
		_bind_player(player_node)


func _on_tree_node_added(node: Node) -> void:
	if node.is_in_group("player"):
		call_deferred("_bind_player", node)


func _bind_player(player_node: Node) -> void:
	if player_node == null or not is_instance_valid(player_node) or player_node == _connected_player:
		return

	_connected_player = player_node
	_reset_hud()

	if player_node.has_signal("power_up_started"):
		player_node.power_up_started.connect(_on_power_up_started)
	if player_node.has_signal("power_up_updated"):
		player_node.power_up_updated.connect(_on_power_up_updated)
	if player_node.has_signal("power_up_ended"):
		player_node.power_up_ended.connect(_on_power_up_ended)
	if player_node.has_signal("build_state_changed"):
		player_node.build_state_changed.connect(_on_build_state_changed)
	if player_node.has_signal("weapon_state_changed"):
		player_node.weapon_state_changed.connect(_on_weapon_state_changed)


func _on_power_up_started(power_up_name: String, duration: float) -> void:
	power_up_name_label.text = power_up_name.to_upper()
	power_up_name_label.visible = true
	power_up_name_label.modulate.a = 1.0
	_banner_timer = 0.0
	_banner_active = true

	duration_bar.max_value = maxf(duration, 0.01)
	duration_bar.value = duration
	duration_bar.visible = true


func _on_power_up_updated(time_remaining: float, duration: float) -> void:
	duration_bar.max_value = maxf(duration, 0.01)
	duration_bar.value = maxf(time_remaining, 0.0)
	duration_bar.visible = time_remaining > 0.0


func _on_power_up_ended() -> void:
	duration_bar.value = 0.0
	duration_bar.visible = false
	build_panel.visible = false
	weapon_panel.visible = false
	crosshair.visible = false


func _on_weapon_state_changed(has_weapon: bool, ammo_remaining: int) -> void:
	weapon_panel.visible = has_weapon
	crosshair.visible = has_weapon
	if has_weapon:
		weapon_label.text = "PISTOL  |  AMMO: %d  |  [LMB] SHOOT" % ammo_remaining


func _on_build_state_changed(
	is_unlocked: bool,
	is_active: bool,
	selected_piece: int,
	remaining_builds: int,
	max_builds: int
) -> void:
	build_panel.visible = is_unlocked
	if not is_unlocked:
		return

	if is_active:
		build_mode_label.text = "[E] BUILD: ON (LMB)"
		build_mode_label.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0, 1.0))
	else:
		build_mode_label.text = "[E] BUILD: OFF"
		build_mode_label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.84, 1.0))

	remaining_builds_label.text = "LEFT: %d / %d" % [remaining_builds, max_builds]

	var slots: Array[PanelContainer] = [wall_slot, ramp_slot, pyramid_slot]
	for i: int in range(slots.size()):
		var style: StyleBoxFlat = _selected_slot_style if i == selected_piece else _unselected_slot_style
		slots[i].add_theme_stylebox_override("panel", style)

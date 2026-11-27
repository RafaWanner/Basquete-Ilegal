class_name PowerUpData
extends Resource

enum PowerUpType {
	SPEED_BOOST,
	QUICK_BUILD,
	PISTOL,
}

@export var id: StringName = &"speed_boost"
@export var display_name: String = "Speed Boost"
@export var type: PowerUpType = PowerUpType.SPEED_BOOST
@export var duration: float = 8.0
@export var speed_multiplier: float = 1.65
@export var max_builds: int = 3
@export var structure_lifetime: float = 12.0
@export var ammo_count: int = 1
@export var aura_color: Color = Color(1.0, 0.84, 0.14, 1.0)

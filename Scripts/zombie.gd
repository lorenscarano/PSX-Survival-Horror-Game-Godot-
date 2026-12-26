class_name Zombie extends CharacterBody3D

enum State {IDLE, CHASE, ATTACK, DEAD}

@export_group("Hit Reaction")
@export var stagger_time := 0.35
@export var knockback_strength := 3.0
@export var flash_color := Color.WHITE

var stagger_timer := 0.0
var knockback := Vector3.ZERO
var flash_mat: StandardMaterial3D
var flash_tween: Tween 

@export var max_health := 75
@export var move_speed := 1.4
@export var turn_speed := 5.0
@export var detection_range := 8.0
@export var attack_range := 1.3
@export var attack_damage := 15
@export var attack_cooldown := 1.2
@export var eye_height := -0.1
@export var lose_interest_time := 2.0

## Animaciones
@export_group("Animaciones")
@export var anim_idle := "Zombie Idle/mixamo_com"
@export var anim_walk := "PSX_Infected_TukTukDriver_Rig|ZombieWalk"
@export var anim_attack := "Zombie Attack/mixamo_com"
@export var anim_death := "Zombie Dying/mixamo_com"
@export var attack_hit_delay := 0.5


@onready var model: Node3D = $PSX_Infected_TukTukDriver
@onready var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]

var hit_timer := 0.0

##
var lost_sight_timer := 0.0
var last_know_pos := Vector3.ZERO

const GRAVITY = -9.81

var state := State.IDLE
var health := 0
var attack_timer := 0.0
var player: Player

func can_see_player() -> bool:
	var offset = Vector3(0, eye_height,0)
	var from = global_position + offset
	var to = player.global_position + offset
	var query = PhysicsRayQueryParameters3D.create(from,to)
	query.exclude = [self]
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	return result and result.collider == player

func _ready() -> void:
	health = max_health
	player = get_tree().get_first_node_in_group("player") as Player
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(flash_color, 0.0)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = flash_mat
	play_anim(anim_idle)
	
func play_anim(nombre: String) -> void:
	if anim.current_animation != nombre:
		anim.play(nombre, 0.2)

func take_damage(amount: int) -> void:
	if state == State.DEAD:
		return
	health -= amount
	if health <= 0:
		die()
		return
	hit_react()
	if  state == State.IDLE:
		state = State.CHASE

func hit_react() -> void:
	stagger_timer = stagger_time
	attack_timer = attack_cooldown * 0.5
	if player != null:
		var away := global_position - player.global_position
		away.y = 0
		knockback = away.normalized() * knockback_strength
	hit_timer = 0.0
	anim.stop()
	play_anim(anim_idle)
	flash()

func flash() -> void:
	if flash_mat == null:
		return
	if flash_tween:
		flash_tween.kill()
	flash_mat.albedo_color = flash_color
	flash_tween = create_tween()
	flash_tween.tween_property(flash_mat, "albedo_color:a", 0.0, 0.5)

func die() -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	$CollisionShape3D.set_deferred("disabled", true)
	anim.play(anim_death, 0.1)
	await get_tree().create_timer(3.0).timeout
	queue_free()
	
func face(dir: Vector3, delta: float) -> void:
	if dir == Vector3.ZERO:
		return
	var target_y = atan2(dir.x, dir.z) # el frente del modelo es el +z
	rotation.y = lerp_angle(rotation.y, target_y, turn_speed * delta)
	
func attack() -> void :
	attack_timer = attack_cooldown
	hit_timer = attack_hit_delay
	anim.play(anim_attack,0.1)
	
func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player == null or player.is_dead:
		if anim.current_animation != anim_attack:
			play_anim(anim_idle)
		return
	if stagger_timer > 0.0:
		stagger_timer -= delta
		velocity.x = knockback.x
		velocity.z = knockback.z
		knockback = knockback.move_toward(Vector3.ZERO, knockback_strength * 6.0 * delta)
		velocity.y = -2.0 if is_on_floor() else velocity.y + GRAVITY * delta
		move_and_slide()
		return
	if hit_timer > 0.0:
		hit_timer -= delta
		if hit_timer <= 0.0 and global_position.distance_to(player.global_position) <= attack_range * 1.2 and can_see_player():
			player.take_damage(attack_damage)
	attack_timer = max(attack_timer - delta, 0.0)
	
	var to_player = player.global_position - global_position
	to_player.y = 0
	var distance = to_player.length()
	var dir = to_player.normalized() if distance > 0.01 else Vector3.ZERO
	
	match state:
		State.IDLE:
			if distance <= detection_range and can_see_player():
				last_know_pos = player.global_position
				lost_sight_timer = 0.0
				state = State.CHASE
		State.CHASE:
			if distance <= attack_range:
				state = State.ATTACK
			elif can_see_player():
				last_know_pos = player.global_position
				lost_sight_timer = 0.0
			else:
				lost_sight_timer += delta
				if lost_sight_timer >= lose_interest_time:
					state = State.IDLE
		State.ATTACK:
			if distance > attack_range * 1.2:
				state = State.CHASE
				
	velocity.x = 0
	velocity.z = 0
	
	var move_dir = dir
	
	if state == State.CHASE and lost_sight_timer > 0.0:
		var to_last = last_know_pos - global_position
		to_last.y = 0
		move_dir = to_last.normalized() if to_last.length() > 0.4 else Vector3.ZERO
	
	if state == State.CHASE:
		velocity.x = move_dir.x * move_speed
		velocity.z = move_dir.z * move_speed
	if state == State.CHASE:
		face(move_dir, delta)
	elif state == State.ATTACK:
		face(dir,delta)
	if state == State.ATTACK and attack_timer <= 0.0 and can_see_player():
		attack()
		
	if state == State.CHASE:
		play_anim(anim_walk if move_dir != Vector3.ZERO else anim_idle)
	elif  anim.current_animation != anim_attack:
		play_anim(anim_idle)
	
	if is_on_floor():
		velocity.y = -2
	else:
		velocity.y += GRAVITY * delta
	move_and_slide()

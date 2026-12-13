extends Node3D
@export var character_id := "nader_harbor"
@export var character_name_ar := "نادر"
@export var outfit_color := Color(0.28,0.43,0.62)
@export var skin_color := Color(0.78,0.58,0.43)
@export var hair_color := Color(0.16,0.12,0.10)
@export var hidden_story_character := false
const BRAIN = preload("res://scripts/systems/npc_brain.gd")
const MAX_VOICE_BYTES := 2097152
const LOCAL_VOICE_PATH_PREFIX := "res://audio/characters/"
const VOICE_CACHE_DIRECTORY := "user://voice_cache/"
const VOICE_URL_VALIDATOR = preload("res://scripts/systems/approved_voice_url.gd")
var _lines: Array = []
var _line_index := 0
var _near := false
var _brain: Node
var _voice: AudioStreamPlayer
var _voice_request: HTTPRequest
var _pending_cache_path := ""
var _panel: PanelContainer
var _name_label: Label
var _text_label: Label
var _hint: Label
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _clock := 0.0
var _last_pos := Vector3.ZERO

func _ready() -> void:
	_last_pos = global_position
	_load_lines()
	_build_model()
	_build_interaction()
	_build_ui()
	_brain = Node.new()
	_brain.name = "NPCBrain"
	_brain.set_script(BRAIN)
	_brain.set("persistence_id", character_id)
	_brain.set("schedule_enabled", true)
	_brain.set("home_position", global_position)
	_brain.set("work_position", global_position + Vector3(1.5,0,1))
	add_child(_brain)
	if hidden_story_character:
		visible = false

func _process(delta: float) -> void:
	_clock += delta
	var speed := global_position.distance_to(_last_pos) / maxf(delta,0.001)
	_last_pos = global_position
	var swing := sin(_clock*8.0)*clampf(speed*0.5,0,1)*0.42
	for i in range(_arms.size()): _arms[i].rotation.x = swing if i==0 else -swing
	for i in range(_legs.size()): _legs[i].rotation.x = -swing*0.7 if i==0 else swing*0.7

func get_character_id() -> String:
	return character_id

func interact() -> void:
	if hidden_story_character or not _near: return
	_brain.call("record_interaction","talk")
	if _lines.is_empty():
		_text_label.text = "أهلاً بك! يسعدني أن أراك هنا."
		_panel.visible = true
		return
	var line: Dictionary = _lines[_line_index % _lines.size()]
	_line_index += 1
	_name_label.text = character_name_ar + " — " + str(line.get("emotion_ar","يتحدث"))
	_text_label.text = str(line.get("text_ar",""))
	_panel.visible = true
	_hint.text = "اضغط زر التفاعل لسماع جملة أخرى"
	_play_line_audio(line)

func _load_lines() -> void:
	var f := FileAccess.open("res://data/characters/world_dialogue_ar.json",FileAccess.READ)
	if f == null: return
	var parsed = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary: return
	var data: Dictionary = parsed.get("characters",{}).get(character_id,{})
	character_name_ar = str(data.get("name_ar",character_name_ar))
	var lines = data.get("lines",[])
	if lines is Array: _lines = lines

func _play_line_audio(line: Dictionary) -> void:
	_apply_voice_mix(line)
	var local_path := str(line.get("audio_path",""))
	if _is_approved_local_voice_path(local_path) and ResourceLoader.exists(local_path):
		_voice.stream = load(local_path)
		_voice.play()
		return
	var cache_path := _cache_path(str(line.get("line_id","")))
	if cache_path.is_empty():
		push_warning("Arabic voice cache identifier is invalid for " + character_id)
		return
	if FileAccess.file_exists(cache_path):
		_play_cached(cache_path)
		return
	var url := str(line.get("audio_url",""))
	if url.is_empty():
		return
	if not _is_approved_voice_url(url):
		push_warning("Arabic voice URL is not on the approved HTTPS host for " + character_id)
		return
	if _voice_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_voice_request.cancel_request()
	_pending_cache_path = cache_path
	var error := _voice_request.request(url)
	if error != OK:
		push_warning("Arabic voice download could not start for " + character_id)

func _apply_voice_mix(line: Dictionary) -> void:
	# Subtle playback shaping supports the performance; it does not replace expressive acting.
	var profile: Dictionary = line.get("mix_profile", {})
	_voice.pitch_scale = clampf(float(profile.get("pitch_scale", 1.0)), 0.94, 1.06)
	_voice.volume_db = clampf(float(profile.get("volume_db", 0.0)), -3.0, 1.5)

func _cache_path(line_id: String) -> String:
	if character_id.length() > 64 or line_id.length() > 64:
		return ""
	if not character_id.is_valid_identifier() or not line_id.is_valid_identifier():
		return ""
	var cache_path := "%s%s_%s.mp3" % [VOICE_CACHE_DIRECTORY, character_id, line_id]
	if not _is_safe_voice_cache_path(cache_path):
		return ""
	return cache_path

func _is_approved_local_voice_path(path: String) -> bool:
	return path.begins_with(LOCAL_VOICE_PATH_PREFIX) \
		and path.ends_with(".ogg") \
		and not path.contains("..") \
		and not path.contains("\\") \
		and not path.contains("\n") \
		and not path.contains("\r")

func _is_safe_voice_cache_path(path: String) -> bool:
	return path.begins_with(VOICE_CACHE_DIRECTORY) \
		and path.ends_with(".mp3") \
		and path.length() <= 160 \
		and not path.contains("..") \
		and not path.contains("\\") \
		and not path.contains("\n") \
		and not path.contains("\r")

func _play_cached(path: String) -> void:
	if not _is_safe_voice_cache_path(path):
		push_warning("Rejected an unsafe Arabic voice cache path for " + character_id)
		return
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return
	var mp3 := AudioStreamMP3.new()
	mp3.data = file.get_buffer(file.get_length())
	_voice.stream = mp3
	_voice.play()

func _is_approved_voice_url(url: String) -> bool:
	return VOICE_URL_VALIDATOR.is_approved(url)

func _is_valid_mp3_response(headers: PackedStringArray, body: PackedByteArray) -> bool:
	if body.is_empty() or body.size() > MAX_VOICE_BYTES or body.size() < 3:
		return false
	var approved_content_type := false
	for header in headers:
		var normalized := str(header).strip_edges().to_lower()
		if normalized.begins_with("content-type:"):
			var content_type := normalized.substr("content-type:".length()).strip_edges()
			approved_content_type = content_type.begins_with("audio/mpeg") or content_type.begins_with("audio/mp3") or content_type.begins_with("application/octet-stream")
			break
	if not approved_content_type:
		return false
	var has_id3_header := body[0] == 0x49 and body[1] == 0x44 and body[2] == 0x33
	var has_mpeg_frame_sync := body[0] == 0xFF and body[1] >= 0xE0
	return has_id3_header or has_mpeg_frame_sync

func _on_voice_downloaded(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not _is_valid_mp3_response(headers, body):
		push_warning("Arabic voice download failed validation for " + character_id)
		return
	if not _is_safe_voice_cache_path(_pending_cache_path):
		push_warning("Rejected an unsafe Arabic voice cache destination for " + character_id)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_CACHE_DIRECTORY.trim_suffix("/")))
	var file := FileAccess.open(_pending_cache_path,FileAccess.WRITE)
	if file == null:
		push_warning("Could not cache Arabic voice for " + character_id)
		return
	file.store_buffer(body)
	file.close()
	_play_cached(_pending_cache_path)

func _build_model() -> void:
	_mesh("Torso",_capsule(0.34,1.12),Vector3(0,1.02,0),outfit_color)
	_mesh("Head",_sphere(0.27),Vector3(0,1.88,0),skin_color)
	_mesh("Hair",_sphere(0.285),Vector3(0,2.04,-0.02),hair_color)
	_arms.append(_mesh("ArmLeft",_capsule(0.105,0.82),Vector3(-0.43,1.02,0),outfit_color))
	_arms.append(_mesh("ArmRight",_capsule(0.105,0.82),Vector3(0.43,1.02,0),outfit_color))
	_legs.append(_mesh("LegLeft",_capsule(0.13,0.84),Vector3(-0.17,0.39,0),Color(0.16,0.20,0.27)))
	_legs.append(_mesh("LegRight",_capsule(0.13,0.84),Vector3(0.17,0.39,0),Color(0.16,0.20,0.27)))
	var tag := Label3D.new()
	tag.name = "NameTag"
	tag.text = character_name_ar
	tag.position.y = 2.48
	tag.font_size = 26
	tag.modulate = Color(1,0.92,0.70)
	tag.outline_size = 5
	add_child(tag)

func _build_interaction() -> void:
	var area := Area3D.new()
	area.name = "InteractionArea"
	area.collision_layer = 2
	area.collision_mask = 1
	area.add_to_group("interaction_areas")
	add_child(area)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.8
	shape.shape = sphere
	shape.position.y = 1.0
	area.add_child(shape)
	area.body_entered.connect(_on_enter)
	area.body_exited.connect(_on_exit)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Dialogue"
	add_child(_voice)
	_voice_request = HTTPRequest.new()
	_voice_request.timeout = 25.0
	_voice_request.body_size_limit = MAX_VOICE_BYTES
	_voice_request.max_redirects = 0
	_voice_request.request_completed.connect(_on_voice_downloaded)
	add_child(_voice_request)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_hint = Label.new()
	_hint.text = "اقترب من " + character_name_ar + " واضغط زر التفاعل"
	_hint.text_direction = Control.TEXT_DIRECTION_RTL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left=0.18
	_hint.anchor_top=0.61
	_hint.anchor_right=0.82
	_hint.anchor_bottom=0.68
	_hint.visible=false
	_hint.add_theme_font_size_override("font_size",17)
	_hint.add_theme_color_override("font_color",Color(1,0.83,0.38))
	root.add_child(_hint)
	_panel = PanelContainer.new()
	_panel.name = "GoldenDialogueBox"
	_panel.anchor_left=0.055
	_panel.anchor_top=0.72
	_panel.anchor_right=0.945
	_panel.anchor_bottom=0.96
	_panel.visible=false
	var style := StyleBoxFlat.new()
	style.bg_color=Color(0.10,0.07,0.025,0.95)
	style.border_color=Color(1,0.72,0.16)
	style.set_border_width_all(3)
	style.set_corner_radius_all(7)
	_panel.add_theme_stylebox_override("panel",style)
	root.add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_name_label=Label.new()
	_name_label.text=character_name_ar
	_name_label.text_direction=Control.TEXT_DIRECTION_RTL
	_name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_name_label.add_theme_color_override("font_color",Color(1,0.78,0.25))
	box.add_child(_name_label)
	_text_label=Label.new()
	_text_label.text_direction=Control.TEXT_DIRECTION_RTL
	_text_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_text_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size",22)
	_text_label.add_theme_color_override("font_color",Color(1,0.88,0.50))
	box.add_child(_text_label)

func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_near=true
		_hint.visible=true

func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_near=false
		_panel.visible=false
		_hint.visible=false
		_voice.stop()

func _mesh(n:String,m:Mesh,p:Vector3,c:Color)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=n
	node.mesh=m
	node.position=p
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=c
	mat.roughness=0.82
	node.material_override=mat
	add_child(node)
	return node

func _capsule(r:float,h:float)->CapsuleMesh:
	var m:=CapsuleMesh.new()
	m.radius=r
	m.height=h
	return m

func _sphere(r:float)->SphereMesh:
	var m:=SphereMesh.new()
	m.radius=r
	m.height=r*2
	return m

extends Node

const RECORDINGS := {
	"troll_hit": preload("res://audio/troll-hit.mp3"),
	"release": preload("res://audio/hunt-start.mp3"),
	"artifact_drag": preload("res://audio/artifact-drag.mp3"),
	"gate_break": preload("res://audio/gate-break.mp3"),
	"level_up": preload("res://audio/level-up.mp3"),
	"step-1": preload("res://audio/battle/step-1.wav"),
	"step-2": preload("res://audio/battle/step-2.wav"),
	"step-3": preload("res://audio/battle/step-3.wav"),
	"berserk": preload("res://audio/battle/berserk.wav"),
	"tower": preload("res://audio/battle/ballista.wav"),
	"cannon": preload("res://audio/battle/cannon.wav"),
	"frost": preload("res://audio/battle/frost.wav"),
	"fire": preload("res://audio/battle/fire.wav"),
	"poison": preload("res://audio/battle/poison.wav"),
	"arcane": preload("res://audio/battle/arcane.wav"),
	"select": preload("res://audio/world/select.wav"),
	"command": preload("res://audio/world/command.wav"),
	"build": preload("res://audio/world/build.wav"),
	"upgrade": preload("res://audio/world/upgrade.wav"),
	"gate": preload("res://audio/world/gate.wav"),
	"hit": preload("res://audio/world/hit.wav"),
	"collapse": preload("res://audio/world/collapse.wav"),
	"blade": preload("res://audio/world/blade.wav"),
	"bite": preload("res://audio/world/bite.wav"),
	"howl": preload("res://audio/world/howl.wav"),
	"trained": preload("res://audio/world/trained.wav"),
	"hammer": preload("res://audio/world/hammer.wav"),
	"chop": preload("res://audio/world/chop.wav"),
	"saw": preload("res://audio/world/saw.wav"),
	"timber": preload("res://audio/world/timber.wav"),
	"research": preload("res://audio/world/research.wav"),
	"trade": preload("res://audio/world/trade.wav"),
	"forge": preload("res://audio/world/forge.wav"),
	"ping": preload("res://audio/world/ping.wav"),
	"shield": preload("res://audio/world/shield.wav"),
	"restore": preload("res://audio/world/restore.wav"),
	"shadow": preload("res://audio/world/shadow.wav"),
	"haste": preload("res://audio/world/haste.wav"),
	"blink": preload("res://audio/world/blink.wav"),
	"stun": preload("res://audio/world/stun.wav"),
	"quake": preload("res://audio/world/quake.wav"),
}
const GAINS := {
	"troll_hit": 0.22, "release": 0.65, "berserk": 0.48,
	"step-1": 0.24, "step-2": 0.24, "step-3": 0.24,
	"tower": 0.22, "cannon": 0.38, "frost": 0.17,
	"fire": 0.29, "poison": 0.18, "arcane": 0.22,
	"select": 0.21, "command": 0.23, "build": 0.34, "upgrade": 0.28,
	"gate": 0.31, "hit": 0.23, "collapse": 0.34, "blade": 0.19,
	"bite": 0.25, "howl": 0.32, "trained": 0.26, "hammer": 0.15,
	"chop": 0.19, "saw": 0.11, "timber": 0.21, "research": 0.27,
	"trade": 0.28, "forge": 0.29, "ping": 0.26, "shield": 0.29,
	"restore": 0.26, "shadow": 0.23, "haste": 0.24, "blink": 0.32,
	"stun": 0.32, "quake": 0.43,
}

var players: Dictionary = {}
var volume_linear: float = 1.0:
	set(value):
		volume_linear = value
		for key: String in players:
			players[key].volume_linear = volume_linear * float(players[key].get_meta("gain"))


func play_effect(key: String, attenuation := 1.0, pitch := 1.0) -> void:
	var player: AudioStreamPlayer = players.get(key)
	if player == null:
		player = AudioStreamPlayer.new()
		player.stream = RECORDINGS[key]
		player.max_polyphony = 2 if key in ["troll_hit", "gate_break"] else 1
		add_child(player)
		players[key] = player
	var gain := attenuation * float(GAINS.get(key, 1.0))
	player.set_meta("gain", gain)
	player.volume_linear = volume_linear * gain
	player.pitch_scale = pitch
	player.play()

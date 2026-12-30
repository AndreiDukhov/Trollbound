# godot --headless --path . --script res://tools/edit_siege_loop.gd
# Recut the orchestral section of the original ElevenLabs menu recording.
extends SceneTree

const DIR := "res://audio/music/"
const SPEED := 1.125
const DOWNBEAT := .365


func _initialize() -> void:
	var rate := int(AudioServer.get_mix_rate())
	var stream := AudioStreamMP3.load_from_file(DIR + "menu.mp3")
	var player := stream.instantiate_playback()
	player.start()
	var source := player.mix_audio(SPEED, rate * 56)
	player.stop()
	var result := PackedVector2Array()
	# Start on the brass entry. Overlap the preceding tails before each downbeat,
	# including the wraparound, so a sustained attack can loop sample-accurately.
	var cuts := [Vector2(48,60), Vector2(24,60), Vector2(30,36)]
	var fade := roundi(rate * .21)
	for i in cuts.size():
		var a := roundi((cuts[i].x + DOWNBEAT) * rate / SPEED)
		var b := roundi((cuts[i].y + DOWNBEAT) * rate / SPEED)
		var next := roundi((cuts[(i+1) % cuts.size()].x + DOWNBEAT) * rate / SPEED)
		result.append_array(source.slice(a, b-fade))
		for j in fade:
			var t := smoothstep(0, fade, j)
			result.append(source[b-fade+j].lerp(source[next-fade+j], t))
	var low := Vector2.ZERO
	var response := 1.0 - exp(-TAU * 135.0 / rate)
	var peak := .0
	for i in range(-fade,result.size()):
		low = low.lerp(result[i], response)
		if i >= 0:
			result[i] += .42 * low
			peak = maxf(peak, maxf(absf(result[i].x), absf(result[i].y)))
	var bytes := PackedByteArray()
	bytes.resize(result.size() * 4)
	for i in result.size():
		var sample := result[i] * (31000.0 / peak)
		bytes.encode_s16(i*4, roundi(sample.x))
		bytes.encode_s16(i*4+2, roundi(sample.y))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = true
	wav.data = bytes
	var err := wav.save_to_wav(DIR + "siege.wav")
	print("Siege edit ", wav.get_length(), "s, ", error_string(err))
	quit(err)

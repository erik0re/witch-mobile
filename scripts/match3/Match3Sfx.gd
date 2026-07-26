class_name Match3Sfx
extends RefCounted

const MIX_RATE := 22050


static func play_invalid(player: AudioStreamPlayer) -> void:
	_play_tone(player, 165.0, 0.11, -9.0)


static func play_match_sparkle(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	player.stream = _make_sparkle()
	player.volume_db = -7.0
	player.pitch_scale = 1.0
	player.play()


static func play_combo(player: AudioStreamPlayer, combo: int) -> void:
	var freq := 340.0 + float(maxi(0, combo - 2)) * 85.0
	_play_tone(player, freq, 0.075, -7.0)


static func play_mushroom_warn_pulse(player: AudioStreamPlayer, pulse_index: int) -> void:
	var freq := 220.0 + float(pulse_index) * 55.0
	_play_tone(player, freq, 0.09, -10.0)


static func play_mushroom_transform(player: AudioStreamPlayer) -> void:
	_play_tone(player, 410.0, 0.1, -8.0)


static func _play_tone(player: AudioStreamPlayer, freq: float, duration: float, volume_db: float) -> void:
	if player == null:
		return
	player.stream = _make_tone(freq, duration)
	player.volume_db = volume_db
	player.pitch_scale = 1.0
	player.play()


static func _make_tone(freq: float, duration: float) -> AudioStreamWAV:
	var frame_count := maxi(1, int(MIX_RATE * duration))
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	for i in frame_count:
		var t := float(i) / float(MIX_RATE)
		var envelope := exp(-t * 14.0)
		var sample := sin(TAU * freq * t) * envelope
		var sample_i := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream


static func _make_sparkle() -> AudioStreamWAV:
	## Bright ascending twinkle — layered high tones + a little noise shimmer.
	var duration := 0.28
	var frame_count := maxi(1, int(MIX_RATE * duration))
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	var tones: Array[Dictionary] = [
		{"freq": 987.8, "start": 0.0, "amp": 0.5},
		{"freq": 1318.5, "start": 0.035, "amp": 0.42},
		{"freq": 1568.0, "start": 0.07, "amp": 0.36},
		{"freq": 2093.0, "start": 0.105, "amp": 0.3},
		{"freq": 2637.0, "start": 0.14, "amp": 0.22},
	]
	for i in frame_count:
		var t := float(i) / float(MIX_RATE)
		var sample := 0.0
		for tone in tones:
			var local_t: float = t - float(tone["start"])
			if local_t < 0.0:
				continue
			var amp: float = float(tone["amp"])
			var freq: float = float(tone["freq"])
			var env := exp(-local_t * 16.0) * amp
			sample += sin(TAU * freq * local_t) * env
			sample += sin(TAU * freq * 2.0 * local_t) * env * 0.22
		## Soft glitter noise on the attack.
		if t < 0.18:
			sample += (randf() * 2.0 - 1.0) * exp(-t * 14.0) * 0.1
		var sample_i := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream

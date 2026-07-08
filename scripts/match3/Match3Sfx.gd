class_name Match3Sfx
extends RefCounted

const MIX_RATE := 22050


static func play_invalid(player: AudioStreamPlayer) -> void:
	_play_tone(player, 165.0, 0.11, -9.0)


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

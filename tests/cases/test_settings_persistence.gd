extends RefCounted
## Saved volume and mute settings are applied to AudioManager at startup
## (AudioManagerNode._ready -> apply_saved_settings(SaveManager.load_settings())).

func run(t: Object) -> void:
	var manager: AudioManagerNode = AudioManagerNode.new()
	manager._ensure_audio_buses()
	manager._create_players()

	manager.apply_saved_settings({
		"sfx_volume": 0.3,
		"music_volume": 0.2,
		"sfx_muted": true,
		"music_muted": true,
	})
	t.check(is_equal_approx(manager.sfx_volume, 0.3), "saved SFX volume is applied")
	t.check(is_equal_approx(manager.music_volume, 0.2), "saved music volume is applied")
	t.check(manager.sfx_muted, "saved SFX mute is applied")
	t.check(manager.music_muted, "saved music mute is applied")
	var sfx_bus: int = AudioServer.get_bus_index(manager.BUS_SFX)
	var music_bus: int = AudioServer.get_bus_index(manager.BUS_MUSIC)
	t.check(sfx_bus != -1 and AudioServer.is_bus_mute(sfx_bus), "SFX bus is muted after load")
	t.check(music_bus != -1 and AudioServer.is_bus_mute(music_bus), "music bus is muted after load")

	manager.apply_saved_settings({"sfx_muted": false})
	t.check(not manager.sfx_muted, "a later load can unmute SFX")
	t.check(is_equal_approx(manager.sfx_volume, 0.3), "missing keys keep the current SFX volume")
	t.check(manager.music_muted, "missing keys keep the current music mute")
	t.check(is_equal_approx(
		AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(0.3)),
		"SFX bus volume matches the saved volume")

	manager.apply_saved_settings({"sfx_volume": 4.0, "music_volume": -1.0})
	t.check(is_equal_approx(manager.sfx_volume, 1.0), "out-of-range SFX volume is clamped")
	t.check(is_equal_approx(manager.music_volume, 0.0), "out-of-range music volume is clamped")

	var defaults: Dictionary = SaveManager.load_settings() if SaveManager else {}
	t.check(defaults.has("sfx_volume") and defaults.has("music_muted"),
		"load_settings always returns the audio keys")

	manager.free()
	# The buses are global; put them back to the live AudioManager's state.
	if AudioManager:
		AudioManager._apply_sfx_volume()
		AudioManager._apply_music_volume()

extends SceneTree

# godot --headless --path . --script res://tools/check_localization.gd
var _cyrillic := RegEx.create_from_string("[А-Яа-яЁё]")
var _format := RegEx.create_from_string("%(?:%|[-+0-9.]*[sdif])")
var _errors := 0


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	TranslationServer.set_locale("en")
	var english := TranslationServer.get_translation_object("en")
	if english == null or english.get_message_count() == 0:
		push_error("Missing English translation")
		quit(1)
		return
	for source: String in english.get_message_list():
		var translated := tr(source)
		if translated.is_empty() or _cyrillic.search(translated) != null:
			_error("Untranslated: " + source)
		if _placeholders(source) != _placeholders(translated):
			_error("Formatting mismatch: " + source)
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	if content is Dictionary:
		_check_content(content)
	else:
		_error("Could not read game content")
	TranslationServer.set_locale("ru")
	if tr("Настройки") != "Настройки":
		_error("Could not switch back to Russian")
	print("Checked %d English messages, %d errors" % [english.get_message_count(), _errors])
	quit(1 if _errors else 0)


func _placeholders(message: String) -> PackedStringArray:
	var result := PackedStringArray()
	for token in _format.search_all(message):
		result.append(token.get_string())
	return result


func _check_content(value: Variant) -> void:
	if value is Dictionary:
		_check_content(value.values())
	elif value is Array:
		for item in value:
			_check_content(item)
	elif value is String and _cyrillic.search(value) != null and tr(value) == value:
		_error("Missing content translation: " + value)


func _error(message: String) -> void:
	push_error(message)
	_errors += 1

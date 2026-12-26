@tool
extends Window

const Util = preload("./util.gd")

@onready var _text_edit : TextEdit = $VBoxContainer/TextEdit
@onready var ok_button : Button = $VBoxContainer/HBoxContainer/Ok
@onready var clipboard_button : Button = $VBoxContainer/HBoxContainer2/CopyToClipboard

func _ready():
	if Util.is_in_edited_scene(self):
		return
	connect("close_requested", hide)
	ok_button.connect("pressed", hide)
	clipboard_button.connect("pressed", _on_CopyToClipboard_pressed)

func set_code(code: String):
	_text_edit.text = code

func _on_CopyToClipboard_pressed():
	_text_edit.select_all()
	DisplayServer.clipboard_set(_text_edit.text)

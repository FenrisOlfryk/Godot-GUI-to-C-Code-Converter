@tool
extends Window

const Util = preload("./util.gd")

@onready var members_text_edit : TextEdit = $VBoxContainer/MemberTextEdit
@onready var construct_text_edit : TextEdit = $VBoxContainer/ConstructTextEdit
@onready var ok_button : Button = $VBoxContainer/HBoxContainer/Ok
@onready var clipboard_construct : Button = $VBoxContainer/HBoxContainer2/CopyConstruction
@onready var clipboard_members : Button = $VBoxContainer/HBoxContainer2/CopyMembers

func _ready():
	if Util.is_in_edited_scene(self):
		return
	connect("close_requested", hide)
	ok_button.connect("pressed", hide)
	clipboard_construct.connect("pressed", _on_CopyConstruct_pressed)
	clipboard_members.connect("pressed", _on_CopyMembers_pressed)

func set_members_code(code: String):
	members_text_edit.text = code

func set_construct_code(code: String):
	construct_text_edit.text = code

func _on_CopyMembers_pressed():
	members_text_edit.select_all()
	DisplayServer.clipboard_set(members_text_edit.text)

func _on_CopyConstruct_pressed():
	construct_text_edit.select_all()
	DisplayServer.clipboard_set(construct_text_edit.text)

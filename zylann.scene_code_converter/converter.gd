@tool

# Converts a scene branch into C++ engine-side code that will build it.

var _vars = []
var _lines = []

var _lines_m = []

func convert_branch(root: Node) -> String:
	_vars.clear()
	_lines.clear()
	_process_node(root, root)
	var del : String = "\n"
	var code := del.join(PackedStringArray(_lines)) 
	return code

func convert_branch_members(root: Node) -> String:
	_lines_m.clear()
	_process_node(root, root)
	var del : String = "\n"
	var code := del.join(PackedStringArray(_lines_m))
	return code

func _process_node(node: Node, root: Node) -> Dictionary:
	var klass_name := node.get_class()
	
	var var_name = ""
	if node != root:
		var_name = _pascal_to_snake(node.name)
		#var_name = _pascal_to_snake(klass_name)	No idea why you wouldn't want the unique name. ~Ekorn
		if var_name in _vars:
			var incremented_name = var_name
			var i = 1
			while incremented_name in _vars:
				i += 1
				# If name ends in number, underscore to disambiguate it without making a double digit number.
				incremented_name = str(var_name, "_", i)
			var_name = incremented_name		
		_vars.append(var_name)
	
	# Create the node in a variable if necessary
	if var_name != "":
		if not _has_default_node_name(node):
			_lines.append(str("// ", node.name))
		if (node.is_in_group("members")):
			_lines.append(str(var_name, " = memnew(", klass_name, ");"))	# If a member, set instead of declare
			_lines_m.append(str(klass_name, " *", var_name, " = nullptr;"))
		else:
			_lines.append(str(klass_name, " *", var_name, " = memnew(", klass_name, ");"))
	
	# Ignore properties which are sometimes overriden by other factors

	var ignored_properties := [
		"grow_horizontal",
		"grow_vertical",
		"layout_mode",
		"texture",
		# Offset is the position value, which is usually set automatically by parent. 
		# You may want to remove these in cases where setting exact position is required.
		"offset_top",
		"offset_bottom",
		"offset_left",
		"offset_right",
	]
	if node is Control:
		if (node.get_parent() is Container) or node == root:
			ignored_properties += [
				"margin_left",
				"margin_right",
				"margin_top",
				"margin_bottom",
				"anchor_left",
				"anchor_right",
				"anchor_top",
				"anchor_bottom"
			]
		if node.get_parent() is TabContainer:
			ignored_properties.append("visible")

	var default_instance : Node = ClassDB.instantiate(klass_name)
	assert(default_instance is Node)

	# Set properties
	var props = ClassDB.class_get_property_list(node.get_class(), false)
	for prop in props:
		if (prop.usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		if prop.name in ignored_properties:
			continue
		var default_value = default_instance.get(prop.name)
		var current_value = node.get(prop.name)
		if current_value != default_value:
			var set_code := _get_property_set_code(node, prop.name, current_value)
			if var_name == "":
				_lines.append(str(set_code, ";"))
			else:
				_lines.append(str(var_name, "->", set_code, ";"))

	default_instance.free()

	# Process children
	if node.get_child_count() > 0:
		_lines.append("")
		
		for i in node.get_child_count():
			var child = node.get_child(i)
			if child.owner == null:
				continue
			var child_info = _process_node(child, root)
			if var_name == "":
				_lines.append(str("add_child(", child_info.var_name, ");"))
			else:
				_lines.append(str(var_name, "->add_child(", child_info.var_name, ");"))
			_lines.append("")
	
	return {
		"var_name": var_name
	}


static func _get_property_set_code(obj: Object, property_name: String, value) -> String:
	var value_code := _value_to_code(value)
	
	# We first check very specific cases for best translation (but requires specific code)
	
	if obj is Control:
		match property_name:
			"margin_left":
				return str("set_margin(MARGIN_LEFT, ", value_code, " * EDSCALE)")
			"margin_right":
				return str("set_margin(MARGIN_RIGHT, ", value_code, " * EDSCALE)")
			"margin_top":
				return str("set_margin(MARGIN_TOP, ", value_code, " * EDSCALE)")
			"margin_bottom":
				return str("set_margin(MARGIN_BOTTOM, ", value_code, " * EDSCALE)")

			"anchors_preset":
				return str("set_anchors_preset(", _get_anchor_flags_code(value), ")")

			"anchor_left":
				return str("set_anchor(MARGIN_LEFT, ", value_code, ")")
			"anchor_right":
				return str("set_anchor(MARGIN_RIGHT, ", value_code, ")")
			"anchor_top":
				return str("set_anchor(MARGIN_TOP, ", value_code, ")")
			"anchor_bottom":
				return str("set_anchor(MARGIN_BOTTOM, ", value_code, ")")
				
			"size_flags_vertical":
				return str("set_v_size_flags(", _get_size_flags_code(value), ")")
			"size_flags_horizontal":
				return str("set_h_size_flags(", _get_size_flags_code(value), ")")
			"size_flags_stretch_ratio":
				return str("set_stretch_ratio(",value, ")")
	
	if obj is CheckButton:
		match property_name:
			"button_pressed":
				return str("set_pressed(",value,")")
	
	if obj is TextureRect:
		match property_name:
			"stretch_mode":
				return str("set_stretch_mode(", _texture_rect_stretch_mode_codes[value], ")")
			"expand_mode":
				return str("set_expand_mode(", _texture_rect_expand_mode_codes[value], ")")
	
	if obj is BoxContainer:
		match property_name:
			"alignment":
				return str("set_alignment(", _box_container_alignment_codes[value], ")")
				
	if obj is SpinBox:
		match property_name:
			"alignment":
				return str("set_horizontal_alignment(", _label_align_codes[value], ")")
			"rounded":
				return str("set_use_rounded_values(",value,")")
			"min_value":
				return str("set_min(",value,")")	# why the fuck? ~Ekorn
			"max_value":
				return str("set_max(",value,")")
	
	if obj is TextEdit:
		match property_name:
			"placeholder_text":
				return str("set_placeholder(",value, ")")
	
	if obj is Label:
		match property_name:
			"horizontal_alignment":
				return str("set_horizontal_alignment(", _label_align_codes[value], ")")
			"vertical_alignment":
				return str("set_vertical_alignment", _label_valign_codes[value], ")")
	
	# Assume regular setter
	return str("set_", property_name, "(", value_code, ")")

static func _value_to_code(v) -> String:
	match(typeof(v)):
		TYPE_BOOL:
			if v:
				return "true"
			else:
				return "false"
		TYPE_VECTOR2:
			return str("Vector2(", v.x, ", ", v.y, ")")
		TYPE_VECTOR3:
			return str("Vector3(", v.x, ", ", v.y, ", ", v.z, ")")
		TYPE_COLOR:
			return str("Color(", v.r, ", ", v.g, ", ", v.b, ", ", v.a, ")")
		TYPE_STRING:
			#return str("\"", v, "\"") 	# You can swap these comments in case you don't need translation.
			return str("TTR(\"", v, "\")")		
		TYPE_OBJECT:
			if v is Resource:
				return "nullptr"
			else:
				return "nullptr"
		_:
			return str(v)


static func _pascal_to_snake(src: String) -> String:
	var dst = ""
	for i in len(src):
		var c : String = src[i]
		dst += c.to_lower()
		if i + 1 < len(src):
			var next_c = src[i + 1]
			if next_c != next_c.to_lower():
				dst += "_"
	return dst


static func _has_default_node_name(node: Node) -> bool:
	var cname = node.get_class()
	if node.name == cname:
		return true
	# Let's go the dumb way
	for i in range(2, 10):
		if node.name == str(cname, i):
			return true
	return false

static func _get_size_flags_code(sf: int) -> String:
	match sf:
		Control.SIZE_EXPAND:
			return "SIZE_EXPAND"
		Control.SIZE_EXPAND_FILL:
			return "SIZE_EXPAND_FILL"
		Control.SIZE_FILL:
			return "SIZE_FILL"
		Control.SIZE_SHRINK_CENTER:
			return "SIZE_SHRINK_CENTER"
		Control.SIZE_SHRINK_END:
			return "SIZE_SHRINK_END"
		_:
			return str(sf)
			
static func _get_anchor_flags_code(sf: int) -> String:
	match sf:
		Control.PRESET_TOP_LEFT:
			return "PRESET_TOP_LEFT"	# Default for most control: you usually won't see this generated
		Control.PRESET_TOP_RIGHT:
			return "PRESET_TOP_RIGHT"
		Control.PRESET_BOTTOM_LEFT:
			return "PRESET_BOTTOM_LEFT"
		Control.PRESET_BOTTOM_RIGHT:
			return "PRESET_BOTTOM_RIGHT"
		Control.PRESET_CENTER_LEFT:
			return "PRESET_CENTER_LEFT"
		Control.PRESET_CENTER_TOP:
			return "PRESET_CENTER_TOP"	
		Control.PRESET_CENTER_RIGHT:
			return "PRESET_CENTER_RIGHT"
		Control.PRESET_CENTER_BOTTOM:
			return "PRESET_CENTER_BOTTOM"
		Control.PRESET_CENTER:
			return "PRESET_CENTER"
		Control.PRESET_LEFT_WIDE:
			return "PRESET_LEFT_WIDE"
		Control.PRESET_TOP_WIDE:
			return "PRESET_TOP_WIDE"
		Control.PRESET_RIGHT_WIDE:
			return "PRESET_RIGHT_WIDE"
		Control.PRESET_BOTTOM_WIDE:
			return "PRESET_BOTTOM_WIDE"
		Control.PRESET_VCENTER_WIDE:
			return "PRESET_VCENTER_WIDE"
		Control.PRESET_HCENTER_WIDE:
			return "PRESET_HCENTER_WIDE"
		Control.PRESET_FULL_RECT:
			return "PRESET_FULL_RECT"	
		_:
			return str(sf)
# IF ONLY GODOT ALLOWED US TO GET ENUM NAMES AS STRINGS
const _label_align_codes = {
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_LEFT: "HORIZONTAL_ALIGNMENT_LEFT",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_CENTER: "HORIZONTAL_ALIGNMENT_CENTER",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_RIGHT: "HORIZONTAL_ALIGNMENT_RIGHT",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_FILL: "HORIZONTAL_ALIGNMENT_FILL"
}

const _label_valign_codes = {
	VerticalAlignment.VERTICAL_ALIGNMENT_TOP: "VERTICAL_ALIGNMENT_TOP",
	VerticalAlignment.VERTICAL_ALIGNMENT_CENTER: "VERTICAL_ALIGNMENT_CENTER",
	VerticalAlignment.VERTICAL_ALIGNMENT_BOTTOM: "VERTICAL_ALIGNMENT_BOTTOM",
	VerticalAlignment.VERTICAL_ALIGNMENT_FILL: "VERTICAL_ALIGNMENT_FILL"
}

const _box_container_alignment_codes = {
	BoxContainer.ALIGNMENT_BEGIN: "ALIGNMENT_BEGIN",
	BoxContainer.ALIGNMENT_CENTER: "ALIGNMENT_CENTER",
	BoxContainer.ALIGNMENT_END: "ALIGNMENT_END",
}

const _texture_rect_stretch_mode_codes = {
	TextureRect.STRETCH_SCALE: "TextureRect::STRETCH_SCALE",
	TextureRect.STRETCH_TILE: "TextureRect::STRETCH_TILE",
	TextureRect.STRETCH_KEEP: "TextureRect::STRETCH_KEEP",
	TextureRect.STRETCH_KEEP_CENTERED: "TextureRect::STRETCH_KEEP_CENTERED",
	TextureRect.STRETCH_KEEP_ASPECT: "TextureRect::STRETCH_KEEP_ASPECT",
	TextureRect.STRETCH_KEEP_ASPECT_CENTERED: "TextureRect::STRETCH_KEEP_ASPECT_CENTERED",
	TextureRect.STRETCH_KEEP_ASPECT_COVERED: "TextureRect::STRETCH_KEEP_ASPECT_COVERED"
}
const _texture_rect_expand_mode_codes = {
	TextureRect.EXPAND_KEEP_SIZE: "TextureRect::EXPAND_KEEP_SIZE",
	TextureRect.EXPAND_IGNORE_SIZE: "TextureRect::EXPAND_IGNORE_SIZE",
	TextureRect.EXPAND_FIT_WIDTH: "TextureRect::EXPAND_FIT_WIDTH",
	TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL: "TextureRect::EXPAND_FIT_WIDTH_PROPORTIONAL",
	TextureRect.EXPAND_FIT_HEIGHT: "TextureRect::EXPAND_FIT_HEIGHT",
	TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL: "TextureRect::EXPAND_FIT_HEIGHT_PROPORTIONAL",
}

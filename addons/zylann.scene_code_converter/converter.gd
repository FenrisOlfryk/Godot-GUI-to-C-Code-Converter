@tool

# Converts a scene branch into C++ engine-side code that will build it.

var _vars = []
var _lines = []

var _lines_m = []

func convert_branch(root: Node) -> Array:
	_vars.clear()
	_lines.clear()
	_lines_m.clear()
	_process_node(root, root)
	var del : String = "\n"
	var mems := del.join(PackedStringArray(_lines_m))
	var code := del.join(PackedStringArray(_lines)) 
	return [code,mems]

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
	var _name : StringName = obj.get_class()
	var setter : String = ClassDB.class_get_property_setter(_name, property_name)
	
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
			# uses bitfield
			"size_flags_vertical":
				return str("set_v_size_flags(", _get_size_flags_code(value), ")")
			"size_flags_horizontal":
				return str("set_h_size_flags(", _get_size_flags_code(value), ")")
	# Setters that use an enum require special attention since we cannot automatically discern if a property is an enum.
	# We can, however, check if the property is an integer. Enums are just integers: we can skip the search for non-integers
	if (ClassDB.class_get_property(obj, property_name) is int == false):
		return str(setter, "(", value_code, ")")
	var enum_name : StringName = ""
	if (_setter_enums.has(setter)):
		enum_name = _setter_enums[setter]
		return str(setter,"(", _get_enum_flag_string(_name,enum_name,value,true), ")")
	# special cases such as @GlobalScope and TextServer
	match setter:
		"set_horizontal_alignment":
			return str(setter,"(", _get_global_flag_string("HorizontalAlignment",value), ")")
		"set_vertical_alignment":
			return str(setter,"(", _get_global_flag_string("VerticalAlignment",value), ")")
		"set_text_alignment":
			return str(setter,"(", _get_global_flag_string("HorizontalAlignment",value), ")")
		"set_title_alignment":
			return str(setter,"(", _get_global_flag_string("HorizontalAlignment",value), ")")
		"set_icon_alignment":
			return str(setter,"(", _get_global_flag_string("HorizontalAlignment",value), ")")
		"set_vertical_icon_alignment":
			return str(setter,"(", _get_global_flag_string("VerticalAlignment",value), ")")
		"set_title_text_overrun_behavior":
			return str(setter,"(", _get_enum_flag_string("TextServer","OverrunBehavior",value,true), ")")	
		"set_autowrap_mode":
			return str(setter,"(", _get_enum_flag_string("TextServer","AutowrapMode",value,true), ")")	
		"set_text_overrun_behavior":
			return str(setter,"(", _get_enum_flag_string("TextServer","OverrunBehavior",value,true), ")")	
		"set_text_direction":
			return str(setter,"(", _get_enum_flag_string(_name,"TextDirection",value,false), ")")
		
		_:
			return str(setter, "(", value_code, ")")		# Either a normal int, or an unaccounted for enum or bitfield
	
static func _value_to_code(v) -> String:
	match(typeof(v)):
		TYPE_BOOL:
			if v:
				return "true"
			else:
				return "false"
		TYPE_VECTOR2:
			return str("Vector2(", v.x, ", ", v.y, ")")
		TYPE_VECTOR2I:
			return str("Vector2i(", v.x, ", ", v.y, ")")
		TYPE_VECTOR3:
			return str("Vector3(", v.x, ", ", v.y, ", ", v.z, ")")
		TYPE_VECTOR3I:
			return str("Vector3i(", v.x, ", ", v.y, ", ", v.z, ")")
		TYPE_VECTOR4:
			return str("Vector4(", v.x, ", ", v.y, ", ", v.z, ", ", v.w, ")")
		TYPE_VECTOR4I:
			return str("Vector4i(", v.x, ", ", v.y, ", ", v.z, ", ", v.w, ")")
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

static func _get_enum_flag_string(klass_name: StringName, enum_name: StringName, flag: int, append_class: bool) -> String:
	var constants : PackedStringArray = ClassDB.class_get_enum_constants(klass_name,enum_name)
	var return_string = constants[flag]
	if (append_class):
		return str(klass_name,"::",return_string)
	else:
		return return_string
		
# This exists for cleanliness.
static func _get_global_flag_string(enum_name: StringName, flag: int) -> String:
	match enum_name:
		"HorizontalAlignment":
			return _h_align_codes[flag]
		"VerticalAlignment":
			return _v_align_codes[flag]
		_:
			return ""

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

const _setter_enums = {
	"set_title_position":"TitlePosition",
	"set_alignment":"AlignmentMode",		# This works for multiple container nodes
	"set_stretch_mode":"StretchMode",
	"set_expand_mode":"ExpandMode",
	"set_select_mode":"SelectMode",
	"set_icon_mode":"IconMode",
	"set_virtual_keyboard_type":"VirtualKeyboardType",
	"set_h_axis_stretch_mode":"AxisStretchMode",
	"set_v_axis_stretch_mode":"AxisStretchMode",
	"set_tab_alignment":"AlignmentMode",
	"set_tab_sizing":"SizingMode",
	"set_tab_close_display_policy":"CloseButtonDisplayPolicy",
	"set_dragger_visibility":"DraggerVisibility",
	"set_horizontal_scroll_mode":"ScrollMode",
	"set_vertical_scroll_mode":"ScrollMode",
	"set_scroll_hint_mode":"ScrollHintMode",
	"set_underline_mode":"UnderlineMode",
	"set_action_mode":"ActionMode",
}
			
const _h_align_codes = {
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_LEFT: "HORIZONTAL_ALIGNMENT_LEFT",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_CENTER: "HORIZONTAL_ALIGNMENT_CENTER",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_RIGHT: "HORIZONTAL_ALIGNMENT_RIGHT",
	HorizontalAlignment.HORIZONTAL_ALIGNMENT_FILL: "HORIZONTAL_ALIGNMENT_FILL"
}

const _v_align_codes = {
	VerticalAlignment.VERTICAL_ALIGNMENT_TOP: "VERTICAL_ALIGNMENT_TOP",
	VerticalAlignment.VERTICAL_ALIGNMENT_CENTER: "VERTICAL_ALIGNMENT_CENTER",
	VerticalAlignment.VERTICAL_ALIGNMENT_BOTTOM: "VERTICAL_ALIGNMENT_BOTTOM",
	VerticalAlignment.VERTICAL_ALIGNMENT_FILL: "VERTICAL_ALIGNMENT_FILL"
}

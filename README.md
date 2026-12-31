Scene code converter
=======================

This plugin helps you convert any branch of nodes into C++ engine code that can be used to develop the Godot Editor. This is particularly useful for making GUIs, and the plugin was primarily developed towards this goal.

This is a fork of a Godot 3 plugin. It has been updated for work for Godot 4.8 . It may work for previous 4.x versions, but they have not been tested.

![Screenshot](ExampleScreeny2.png)


Installation
--------------

This is a regular editor plugin.
- Copy the contents of `zylann.scene_code_converter` into the addons folder in your project, and activate it in your project settings.
- If you do not have an addons folder: copy the whole `addons/zylann.scene_code_converter` into your project instead.
- Activate the plugin in the Addons section of the Project Settings.


Usage
------

- Open the Godot Editor and open the scene containing the nodes you want to convert.
- When the plugin is activated: a new button will appear in the main viewport's toolbar, in `2D` mode.
![Screenshot](ExampleScreeny1.png)

- To generate nodes as member variables, create a group called `members` and add the desired member nodes to that group.
![Screenshot](ExampleScreeny3.png)

- Select the root node of the branch you want to convert.
- If you notice a lack of certain nodes in the generated code: ensure you have selected the correct node, and then reconvert.
- Click the `Convert to Engine Code` button
- This will open a popup window with the generated code.
- Member Code may be added to the header file where your class resides.
- Construction Code may be added to the constructor of the root node's C++ class.
- You may want to adjust a few things in the generated code:
	- Names are generated from the node names in the inspector. 
	- It's possible that some of the code is invalid.
	- Sometimes nodes have resources on them like textures, but in engine code resources are handled differently. The plugin currently leaves them out.


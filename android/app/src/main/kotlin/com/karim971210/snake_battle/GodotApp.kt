package com.karim971210.snake_battle

import org.godotengine.godot.GodotActivity

class GodotApp : GodotActivity() {
    override fun getCommandLine(): List<String> {
        val args = super.getCommandLine().toMutableList()
        val color = intent.getLongExtra("battle_skin_color", 0xFF4CAF50L)
        val rgb = color.toInt() and 0x00FFFFFF
        val background = intent.getStringExtra("battle_background_id") ?: "forest"
        args.add("--")
        args.add("skin_color=#%06X".format(rgb))
        args.add("background=$background")
        return args
    }
}

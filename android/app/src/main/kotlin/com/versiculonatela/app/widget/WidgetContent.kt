package com.versiculonatela.app.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import kotlin.random.Random

/**
 * Escolhe o que aparece na tela: versículos selecionados e frases de ânimo
 * (assets/tela.json). Não repete enquanto houver algo inédito e dá
 * preferência ao que a pessoa contou que está vivendo.
 */
object WidgetContent {
    private const val MEMORY = 400

    fun next(context: Context) {
        val prefs = HomeWidgetPlugin.getData(context)
        val current = prefs.getString("verse_id", null)
        val recent = prefs.getString("recent_verse_ids", "")
            .orEmpty().split(',').filter { it.isNotBlank() }
        val wanted = when (prefs.getString("widget_content", "ambos")) {
            "versiculos" -> "v"
            "frases" -> "f"
            else -> null
        }
        val needs = prefs.getString("heart_themes", "")
            .orEmpty().split(',').filter { it.isNotBlank() }

        val all = load(context).filter { wanted == null || it.getString("k") == wanted }
        if (all.isEmpty()) return
        val seen = recent.toSet() + setOfNotNull(current)
        // Acabou o inédito: libera a metade vista há mais tempo.
        val pool = all.filter { it.getString("id") !in seen }.ifEmpty {
            val last = recent.takeLast(all.size / 2).toSet() + setOfNotNull(current)
            all.filter { it.getString("id") !in last }.ifEmpty { all }
        }
        // Em "ambos", versículo e frase se alternam.
        val kind = if (wanted == null) {
            if (current?.startsWith("f:") == true) "v" else "f"
        } else null
        val mixed = pool.filter { kind == null || it.getString("k") == kind }.ifEmpty { pool }
        val personal = if (needs.isNotEmpty() && Random.nextInt(3) < 2) {
            mixed.filter { item ->
                val themes = item.getJSONArray("h")
                (0 until themes.length()).any { themes.getString(it) in needs }
            }
        } else emptyList()
        val chosen = personal.ifEmpty { mixed }.random()

        prefs.edit()
            .putString("verse_id", chosen.getString("id"))
            .putString("verse_text", chosen.getString("t"))
            .putString("verse_reference", chosen.getString("r"))
            .putString(
                "recent_verse_ids",
                (recent + listOfNotNull(current)).takeLast(MEMORY).joinToString(","),
            )
            .apply()
    }

    fun redraw(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val data = WidgetPreferences.read(context)
        for (id in manager.getAppWidgetIds(
            ComponentName(context, VersiculoWidgetReceiver::class.java))) {
            manager.updateAppWidget(id, VersiculoWidgetReceiver.buildRemoteViews(context, data))
        }
        for (id in manager.getAppWidgetIds(
            ComponentName(context, VersiculoCompactWidgetReceiver::class.java))) {
            manager.updateAppWidget(
                id, VersiculoCompactWidgetReceiver.buildRemoteViews(context, data))
        }
    }

    private fun load(context: Context): List<JSONObject> {
        val raw = context.assets.open("flutter_assets/assets/tela.json")
            .bufferedReader(Charsets.UTF_8).use { it.readText() }
        val array = JSONArray(raw)
        return List(array.length()) { array.getJSONObject(it) }
    }
}

package com.versiculonatela.app.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.versiculonatela.app.MainActivity
import com.versiculonatela.app.R

/** Exibe o versículo escolhido pelo app ou pelo atualizador nativo. */
class VersiculoWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = WidgetPreferences.read(context)
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, buildRemoteViews(context, data))
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_NEXT) {
            try {
                WidgetContent.next(context)
            } catch (_: Exception) {
                // Mantém o texto atual se o arquivo não puder ser lido.
            }
            WidgetContent.redraw(context)
            return
        }
        super.onReceive(context, intent)
    }

    companion object {
        private const val ACTION_NEXT = "com.versiculonatela.app.TROCAR"

        fun buildRemoteViews(context: Context, data: WidgetData): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_versiculo)
            views.setTextViewText(R.id.widget_verse_text, data.quoted)
            views.setTextViewText(R.id.widget_verse_reference, data.verseReference)
            views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (data.dark) R.drawable.widget_escuro else android.R.color.transparent,
            )
            val change = PendingIntent.getBroadcast(
                context,
                7,
                Intent(context, VersiculoWidgetReceiver::class.java).setAction(ACTION_NEXT),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_next, change)
            val openApp = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, openApp)
            return views
        }
    }
}

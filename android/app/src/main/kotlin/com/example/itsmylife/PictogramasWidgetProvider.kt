package com.example.itsmylife

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget 2×2 de Pictogramas para el escritorio Android.
 *
 * Permite que personas con discapacidad cognitiva verbal o no verbal abran
 * con un toque todos sus pictogramas o expresen al instante "Ayuda", "Agua"
 * o "Casa" (la app abre directo en el pictograma y lo lee en voz alta sin
 * exigir PIN).
 */
class PictogramasWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val intentTodos = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("itsmylife://pictogramas")
        )
        val intentAyuda = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("itsmylife://pictogramas?id=necesito_ayuda")
        )
        val intentAgua = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("itsmylife://pictogramas?id=vaso_agua")
        )
        val intentCasa = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("itsmylife://pictogramas?id=ir_a_casa")
        )

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.pictogramas_widget)
            views.setOnClickPendingIntent(R.id.picto_btn_todos, intentTodos)
            views.setOnClickPendingIntent(R.id.picto_btn_ayuda, intentAyuda)
            views.setOnClickPendingIntent(R.id.picto_btn_agua, intentAgua)
            views.setOnClickPendingIntent(R.id.picto_btn_casa, intentCasa)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}

package com.example.itsmylife

import androidx.core.content.FileProvider

/**
 * FileProvider exclusivo del actualizador in-app para evitar conflictos de
 * fusión de manifiesto con otros plugins que también declaran FileProvider.
 */
class ActualizacionFileProvider : FileProvider()

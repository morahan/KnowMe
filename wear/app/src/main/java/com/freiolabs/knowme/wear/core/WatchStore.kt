package com.freiolabs.knowme.wear.core

import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.UUID

/** The watch's one file. Written whole to a temporary file and renamed, so a crash never leaves half a file. */
class WatchStore(private val file: File) {
    /** The saved state, or a new one with its own id on a first run. */
    fun load(): WatchState {
        if (file.exists()) {
            runCatching { WatchJson.decodeFromString(WatchState.serializer(), file.readText()) }.getOrNull()?.let { return it }
            // A file we cannot read is set aside, never written over.
            file.renameTo(File(file.parentFile, "${file.name}.unreadable-${System.currentTimeMillis()}"))
        }
        return WatchState(watchId = UUID.randomUUID().toString()).also { runCatching { save(it) } }
    }

    fun save(state: WatchState) {
        file.parentFile?.mkdirs()
        val temporary = File(file.parentFile, "${file.name}.tmp")
        temporary.writeText(WatchJson.encodeToString(WatchState.serializer(), state))
        Files.move(temporary.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING)
    }
}

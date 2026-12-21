package net.torosamy.torosamyElevator.utils

import net.torosamy.torosamyElevator.TorosamyElevator
import net.torosamy.torosamyElevator.listener.DownElevatorListener
import net.torosamy.torosamyElevator.listener.UpElevatorListener


object ListenerUtil {
    fun registerListener() {
        TorosamyElevator.getInstance().server.pluginManager.registerEvents(DownElevatorListener(),TorosamyElevator.getInstance())
        TorosamyElevator.getInstance().server.pluginManager.registerEvents(UpElevatorListener(),TorosamyElevator.getInstance())
    }
}
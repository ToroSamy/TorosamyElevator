package net.torosamy.torosamyElevator.utils

import net.torosamy.torosamyCore.config.Config
import net.torosamy.torosamyCore.config.ConfigFile
import net.torosamy.torosamyElevator.TorosamyElevator
import net.torosamy.torosamyElevator.config.LangConfig
import net.torosamy.torosamyElevator.config.MainConfig


object ConfigUtil {
    private val configs: ArrayList<Config> = ArrayList()

    var mainConfig: MainConfig = MainConfig()
    var langConfig: LangConfig = LangConfig()

    fun initConfig() {
        configs.clear()
        configs.add(Config(mainConfig, ConfigFile(TorosamyElevator.getInstance(),"config.yml")))
        configs.add(Config(langConfig, ConfigFile(TorosamyElevator.getInstance(),"lang.yml")))
    }

    fun reloadConfig() {
        for (config in configs) {
            config.load()
        }
    }

    fun saveConfig() {
        for (config in configs) {
            config.save()
        }
    }
}
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
    if (name in setOf("tencent_rtc_sdk", "iris_method_channel", "agora_rtc_engine")) {
        // The RTC plugins default to API 31 and older Android build tools.
        buildscript.configurations.configureEach {
            resolutionStrategy.force("com.android.tools.build:gradle:${com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION}")
        }
        afterEvaluate {
            val app = project(":app").extensions.getByType<com.android.build.api.dsl.ApplicationExtension>()
            extensions.getByType<com.android.build.api.dsl.LibraryExtension>().compileSdk = app.compileSdk
        }
    }
    // Keep the Flutter bridge on its matching native SDK version, voice only.
    configurations.configureEach {
        exclude(group = "io.agora.rtc", module = "full-screen-sharing")
        resolutionStrategy.eachDependency {
            if (requested.group == "io.agora.rtc" && requested.name == "full-sdk") {
                useTarget("io.agora.rtc:voice-rtc-basic:${requested.version}")
            }
        }
    }
    if (name == "super_player") {
        pluginManager.withPlugin("com.android.library") {
            dependencies.constraints.add("implementation", "androidx.appcompat:appcompat:1.1.0")
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

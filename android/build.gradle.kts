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
    if (name == "tencent_rtc_sdk") {
        // The plugin declares AGP 7.2 / API 31. Build it with the host toolchain.
        buildscript.configurations.configureEach {
            resolutionStrategy.force("com.android.tools.build:gradle:${com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION}")
        }
        afterEvaluate {
            val app = project(":app").extensions.getByType<com.android.build.api.dsl.ApplicationExtension>()
            extensions.getByType<com.android.build.api.dsl.LibraryExtension>().compileSdk = app.compileSdk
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

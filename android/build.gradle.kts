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
    
    afterEvaluate {
        if (hasProperty("android")) {
            try {
                val ext = extensions.getByName("android")
                val getNamespaceMethod = ext.javaClass.getMethod("getNamespace")
                val namespaceStr = getNamespaceMethod.invoke(ext) as? String
                if (namespaceStr == null || namespaceStr.isEmpty()) {
                    val setNamespaceMethod = ext.javaClass.getMethod("setNamespace", String::class.java)
                    setNamespaceMethod.invoke(ext, project.group.toString())
                }
            } catch (e: Exception) {
            }
        }
        try {
            val javaVersion = JavaVersion.VERSION_11
            val androidExt = extensions.getByName("android")
            val compileOptions = androidExt.javaClass.getMethod("getCompileOptions").invoke(androidExt)
            compileOptions.javaClass.getMethod("setSourceCompatibility", JavaVersion::class.java).invoke(compileOptions, javaVersion)
            compileOptions.javaClass.getMethod("setTargetCompatibility", JavaVersion::class.java).invoke(compileOptions, javaVersion)

            project.tasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinCompile::class.java).configureEach {
                kotlinOptions.jvmTarget = "11"
            }
        } catch (e: Exception) {
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}


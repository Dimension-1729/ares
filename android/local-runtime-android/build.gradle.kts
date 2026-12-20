plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("com.chaquo.python") version "17.2.0"
}

val repoRoot = rootProject.projectDir.parentFile
val robolectricVersion = providers.gradleProperty("robolectricVersion").get()
val stagedDir = repoRoot.resolve("build/local-runtime/staged")
val cacheDirOverride = providers.gradleProperty("localRuntimeCacheDir").orNull
    ?: providers.environmentVariable("ARES_LOCAL_RUNTIME_CACHE").orNull
val hermesRepoOverride = providers.gradleProperty("localHermesRepo").orNull
    ?: providers.environmentVariable("ARES_LOCAL_HERMES_REPO").orNull

fun resolvePython314(): String {
    val override = providers.gradleProperty("localRuntimeBuildPython").orNull
        ?: providers.environmentVariable("ARES_LOCAL_RUNTIME_PYTHON").orNull
    if (!override.isNullOrBlank()) return override
    val candidates = listOf(
        "/opt/homebrew/bin/python3.14",
        "/usr/local/bin/python3.14",
        "/usr/bin/python3.14",
    )
    return candidates.firstOrNull { file(it).canExecute() } ?: "python3.14"
}

val buildPythonBin = resolvePython314()

val prepareLocalRuntimeInputs = tasks.register<Exec>("prepareLocalRuntimeInputs") {
    workingDir(repoRoot)
    val cmd = mutableListOf(
        buildPythonBin,
        "-m",
        "tools.local_runtime.prepare_local_runtime_inputs",
        "--output",
        stagedDir.absolutePath,
    )
    if (!cacheDirOverride.isNullOrBlank()) {
        cmd += listOf("--cache-dir", cacheDirOverride)
    }
    if (!hermesRepoOverride.isNullOrBlank()) {
        cmd += listOf("--hermes-repo", hermesRepoOverride)
    }
    environment("PYTHONPATH", "")
    commandLine(cmd)
    inputs.file(repoRoot.resolve("tools/local_runtime/prepare_local_runtime_inputs.py"))
    inputs.file(repoRoot.resolve("android/local-runtime/runtime-artifacts.lock.json"))
    inputs.file(repoRoot.resolve("android/local-runtime/requirements-hermes-mobile-android-314.lock"))
    inputs.file(repoRoot.resolve("third_party/local-runtime-notice.md"))
    inputs.file(repoRoot.resolve("tools/local_runtime/python-launcher/hermes_python_launcher.c"))
    inputs.file(repoRoot.resolve("tools/local_runtime/android_python_launcher.py"))
    outputs.dir(stagedDir)
    outputs.upToDateWhen { false }
}

android {
    namespace = "com.hermesagent.ares.localruntime"
    compileSdk = 36

    defaultConfig {
        minSdk = 24
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    sourceSets {
        getByName("main") {
            assets.srcDirs("src/main/assets", stagedDir.resolve("assets").absolutePath)
            jniLibs.srcDirs(
                "src/main/jniLibs",
                stagedDir.resolve("llama-jni").absolutePath,
                // Executable python3 launcher (libhermes_python.so); see android_python_launcher.py.
                stagedDir.resolve("python-launcher").absolutePath,
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    testOptions {
        unitTests.isIncludeAndroidResources = true
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

chaquopy {
    defaultConfig {
        version = "3.14"
        buildPython(buildPythonBin)
        pyc {
            src = false
        }
        pip {
            options(
                "--require-hashes",
                "--find-links",
                stagedDir.resolve("wheels").absolutePath,
            )
            install(
                "-r",
                repoRoot.resolve("android/local-runtime/requirements-hermes-mobile-android-314.lock").absolutePath,
            )
        }
    }
    sourceSets {
        getByName("main") {
            // Hermes source is extracted from verified .tgz asset onto the real
            // Android filesystem (filesDir/local-hermes/snapshots/<commit>/source),
            // never bundled inside Chaquopy's zip importer.
            srcDirs("src/main/python")
        }
    }
}

tasks.matching {
    it.name == "preBuild" ||
        it.name.contains("PythonRequirements") ||
        it.name.contains("Assets") ||
        it.name.contains("JniLib")
}.configureEach {
    dependsOn(prepareLocalRuntimeInputs)
}

dependencies {
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:$robolectricVersion")
    testImplementation("org.json:json:20261213")
}

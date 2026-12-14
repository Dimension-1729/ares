import com.android.build.gradle.internal.api.ApkVariantOutputImpl
import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
   id("com.android.application")
   id("dev.flutter.flutter-gradle-plugin")
}

// Shared by app and flutter_tts native regressions.
val robolectricVersion = providers.gradleProperty("robolectricVersion").get()

val keystoreProperties = Properties()
val keystorePath = rootProject.projectDir.parentFile.resolve("key.properties")
val minimumInstalledVersionCode = 2127
// No build installs packages or checks for updates. CI sets this only for the
// separate Play AAB, which gets its own manifest overlay and version-code lane.
val dartDefines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
fun dartFlag(name: String): Boolean {
    val flags = dartDefines.filter { it.substringBefore('=') == name }
    require(flags.size <= 1 && flags.all { it == "$name=true" || it == "$name=false" }) {
        "Set --dart-define=$name once, to true or false"
    }
    return flags.singleOrNull() == "$name=true"
}
val playEnvironment = providers.environmentVariable("ARES_PLAY_BUILD").orNull
require(playEnvironment in setOf(null, "false", "true")) { "ARES_PLAY_BUILD must be true or false" }
val playBuild = playEnvironment == "true"
require(playBuild == dartFlag("ARES_PLAY_BUILD")) {
    "ARES_PLAY_BUILD environment and Dart define must agree; set both for a Play build"
}
val parked = dartFlag("ARES_PARKED_AUTOMOTIVE")
val parkedEnvironment = providers.environmentVariable("ARES_PARKED_AUTOMOTIVE").orNull
require(parkedEnvironment == null || parkedEnvironment == parked.toString()) {
    "Select Automotive using --dart-define=ARES_PARKED_AUTOMOTIVE, not the environment alone"
}
val localRuntimeEnvironment = providers.environmentVariable("ARES_LOCAL_RUNTIME").orNull
require(localRuntimeEnvironment in setOf(null, "false", "true")) {
    "ARES_LOCAL_RUNTIME must be true or false"
}
val localRuntime = localRuntimeEnvironment == "true"
val embeddedTailscaleEnvironment = providers.environmentVariable("ARES_EMBEDDED_TAILSCALE").orNull
require(embeddedTailscaleEnvironment in setOf(null, "false", "true")) {
    "ARES_EMBEDDED_TAILSCALE must be true or false"
}
val embeddedTailscale = embeddedTailscaleEnvironment != "false"
val embeddedTailscaleDart = dartDefines.none { it.startsWith("ARES_EMBEDDED_TAILSCALE=") } || dartFlag("ARES_EMBEDDED_TAILSCALE")
require(embeddedTailscale == embeddedTailscaleDart) {
    "ARES_EMBEDDED_TAILSCALE environment and Dart define must agree (both default true)"
}
val githubUpgrade = providers.environmentVariable("ARES_GITHUB_UPGRADE").orNull == "true"
require(!githubUpgrade || localRuntime) {
    "ARES_GITHUB_UPGRADE is only for the on-phone Hermes build that replaces the GitHub app"
}
require(localRuntime == dartFlag("ARES_LOCAL_RUNTIME")) {
    "ARES_LOCAL_RUNTIME environment and Dart define must agree; set both for an experimental local-runtime debug build"
}
require(!(localRuntime && playBuild)) {
    "ARES_LOCAL_RUNTIME cannot be combined with ARES_PLAY_BUILD"
}
require(!(localRuntime && parked)) {
    "ARES_LOCAL_RUNTIME cannot be combined with ARES_PARKED_AUTOMOTIVE"
}
val buildProfile = providers.environmentVariable("ARES_BUILD_PROFILE").orNull
require(buildProfile == null || buildProfile == "full-private-candidate") { "Unknown ARES_BUILD_PROFILE" }
val fullPrivateCandidate = buildProfile == "full-private-candidate"
if (fullPrivateCandidate) {
    require(localRuntime && embeddedTailscale && !playBuild && !parked) {
        "full-private-candidate requires local runtime + embedded Tailscale, and is not Play/parked"
    }
    require(providers.gradleProperty("split-per-abi").orNull != "true") {
        "Full private candidate must use the exact unsplit versionCode"
    }
}
val parkedPreview = parked && !playBuild
val parkedPlay = parked && playBuild
val automotiveCodeOffset = 1_000_000_000
val maxPlayVersionCode = 2_100_000_000
if (parkedPlay) {
    // Flutter also rewrites split APK codes; never run its split path in the AAB lane.
    require(providers.gradleProperty("split-per-abi").orNull != "true") { "Build the Automotive Play AAB without --split-per-abi" }
    require(flutter.versionCode <= maxPlayVersionCode - automotiveCodeOffset) { "Automotive versionCode exceeds the Play limit" }
    val pubspec = rootProject.projectDir.parentFile.resolve("pubspec.yaml").readLines()
    require(pubspec.single { it.startsWith("version:") }.substringAfter(':').trim() == "${flutter.versionName}+${flutter.versionCode}") {
        "Automotive Play identity must come from pubspec.yaml, without Flutter version overrides"
    }
} else if (playBuild) {
    require(flutter.versionCode < automotiveCodeOffset) { "Phone Play versionCode enters the reserved Automotive lane" }
}

if (keystorePath.exists() && !parkedPreview) {
   keystoreProperties.load(FileInputStream(keystorePath))
}

android {
   namespace = "com.hermesagent.hermes_android"
   compileSdk = 36

   compileOptions {
       sourceCompatibility = JavaVersion.VERSION_17
       targetCompatibility = JavaVersion.VERSION_17
       isCoreLibraryDesugaringEnabled = true
   }

   defaultConfig {
       check(flutter.versionCode > minimumInstalledVersionCode) {
           "versionCode ${flutter.versionCode} must be greater than " +
               "$minimumInstalledVersionCode to upgrade the accepted Hermes APK"
       }
       applicationId = if (localRuntime && !githubUpgrade) "com.hermesagent.ares.localdebug" else "com.hermesagent.hermes_android"
       minSdk = if (parked) 33 else 24
       targetSdk = 36
       versionCode = if (parkedPlay) automotiveCodeOffset + flutter.versionCode else flutter.versionCode
       versionName = flutter.versionName
       manifestPlaceholders["appLabel"] = if (localRuntime && !githubUpgrade) "Ares Local Test" else "Ares"
       buildConfigField("boolean", "PLAY_BUILD", playBuild.toString())
       buildConfigField("boolean", "PARKED_AUTOMOTIVE", parked.toString())
       buildConfigField("boolean", "LOCAL_RUNTIME_ENABLED", localRuntime.toString())
       buildConfigField("boolean", "EMBEDDED_TAILSCALE_ENABLED", embeddedTailscale.toString())
       if (localRuntime) {
           ndk {
               abiFilters += listOf("arm64-v8a")
           }
       }
       }

       buildFeatures {
       buildConfig = true
       }

       signingConfigs {
       create("release") {
           if (keystoreProperties.containsKey("storeFile")) {
               storeFile = file(keystoreProperties["storeFile"] as String)
               storePassword = keystoreProperties["storePassword"] as String
               keyAlias = keystoreProperties["keyAlias"] as String
               keyPassword = keystoreProperties["keyPassword"] as String
           }
       }
   }

   buildTypes {
       debug {
           // The guarded Flutter versionCode is the base. The F-Droid ABI-split
           // block below derives per-ABI codes as base * 10 + ABI code; CI
           // verifies the packaged arm64 code against that scheme.
           if (!localRuntime) {
               applicationIdSuffix = if (parkedPreview) ".automotive.preview" else ".dev"
           }
           versionNameSuffix = when {
               localRuntime -> "-local-debug"
               parkedPreview -> "-parked-preview"
               else -> "-dev"
           }
           manifestPlaceholders["appLabel"] = when {
               localRuntime -> "Ares Local Test"
               parkedPreview -> "Ares Parked"
               else -> "Ares Dev"
           }
       }
       release {
           isMinifyEnabled = true
           isShrinkResources = true
           proguardFiles(
               getDefaultProguardFile("proguard-android-optimize.txt"),
               "voice-proguard-rules.pro",
               "reflection-proguard-rules.pro",
           )
           // CI/local analysis may build a release artifact without access to
           // the private distribution keystore. Never fall back to the debug
           // key: leave the APK explicitly unsigned until the real
           // key.properties file is supplied.
           if (keystorePath.exists()) {
               signingConfig = signingConfigs.getByName("release")
           } else if (localRuntime && !githubUpgrade) {
               // Pre-store test APK only. It stays on the side-by-side id and
               // uses the debug certificate so a phone can install it.
               signingConfig = signingConfigs.getByName("debug")
           }
       }
   }

   packaging {
      // Local-runtime builds must extract native libraries to nativeLibraryDir on install: Android's
      // W^X policy only lets the app execve files there (libhermes_python.so, the python3 launcher).
      jniLibs.useLegacyPackaging = localRuntime
      if (localRuntime) {
          // Flutter's plugin can widen the NDK ABI filter for transitive AARs.
          // This opt-in runtime ships only ARM64; never advertise partial
          // secondary-ABI closures lacking CPython and the inference engine.
          jniLibs.excludes += setOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
      }
   }

   if (parked) {
      // This overlay includes the Play install-permission removal.
      sourceSets.getByName(if (parkedPlay) "release" else "debug").manifest.srcFile("src/parked/AndroidManifest.xml")
   } else if (playBuild) {
      // A build-invocation-specific overlay keeps the default GitHub release
      // unchanged without introducing flavour-specific APK names.
      sourceSets.getByName("release").manifest.srcFile("src/play/AndroidManifest.xml")
   }

   androidResources {
       noCompress += "onnx"
       if (localRuntime) {
           noCompress += "tgz"
       }
   }

   dependenciesInfo {
       includeInApk = false
       includeInBundle = false
   }
}

val embeddedTailscaleAbis = if (localRuntime) {
    listOf("arm64-v8a")
} else {
    listOf("arm64-v8a", "armeabi-v7a", "x86_64")
}
val embeddedTailscaleNativeDir = rootProject.projectDir.parentFile
    .resolve("native/tailscale/build/android")
val prepareEmbeddedTailscale = tasks.register<Exec>("prepareEmbeddedTailscale") {
    onlyIf { embeddedTailscale }
    workingDir(rootProject.projectDir.parentFile)
    val sdk = android.sdkDirectory
    commandLine("python3", "tools/prepare_tailscale_android.py", "--ndk", sdk.resolve("ndk/28.2.13676358").absolutePath)
    outputs.upToDateWhen { false }
}
val prepareCandidateContract = tasks.register("prepareCandidateContract") {
    doLast {
        val output = layout.buildDirectory.file("generated/candidateContract/ares-build-contract.json").get().asFile
        output.parentFile.mkdirs()
        output.writeText("""{"schema":1,"fullPrivateCandidate":$fullPrivateCandidate,"localRuntime":$localRuntime,"embeddedTailscale":$embeddedTailscale,"githubUpgrade":$githubUpgrade,"play":$playBuild,"parked":$parked}""")
    }
}
android.sourceSets.getByName("main").assets.srcDir(layout.buildDirectory.dir("generated/candidateContract").get().asFile)
val verifyEmbeddedTailscalePackaging = tasks.register("verifyEmbeddedTailscalePackaging") {
    dependsOn(prepareEmbeddedTailscale)
    doLast {
        val packaged = android.sourceSets.getByName("main").jniLibs.srcDirs
            .any { it.absoluteFile == embeddedTailscaleNativeDir.absoluteFile }
        require(packaged == embeddedTailscale) {
            "Embedded Tailscale source-set inclusion does not match its build flag"
        }
        if (embeddedTailscale) {
            for (abi in embeddedTailscaleAbis) {
                val library = File(embeddedTailscaleNativeDir, "$abi/libares_tailscale.so")
                require(library.isFile && library.length() > 0) {
                    "Missing generated $abi Tailscale library: $library"
                }
            }
        }
    }
}
if (embeddedTailscale) {
    android.sourceSets.getByName("main").jniLibs.srcDir(embeddedTailscaleNativeDir)
}
tasks.matching { it.name == "preBuild" }.configureEach {
    dependsOn(verifyEmbeddedTailscalePackaging)
}

// No profile fallback, signed preview, or debug build with the production package.
// The side-by-side local runtime may be built as release for a pre-store test.
// Store submission still uses the production package and the release key.
androidComponents.beforeVariants { variant ->
    if (parked && variant.buildType != (if (parkedPlay) "release" else "debug")) variant.enable = false
}

kotlin {
   compilerOptions {
       jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
   }
}

flutter {
   source = "../.."
}

// Keep the Library notice/licence available in every distributed APK, not only
// in a repository URL. Source/relink archives accompany the APK separately.
val pushNotices = tasks.register<Sync>("prepareEmbeddedPushNotices") {
    from(rootProject.projectDir.parentFile.resolve("third_party")) {
        include("embedded-push-notice.md", "embedded-push-relink.md")
        include("licenses/embedded-fcm-distributor-LGPL-2.1.txt")
        include("licenses/tailscale-BSD-3-Clause.txt", "tailscale-linked-notices.txt")
        include("NOTICE.md", "licenses/Apache-2.0.txt", "licenses/gradle-NOTICE.txt")
        include("sources/embedded-fcm-distributor-3.1.0/**")
        // Android's asset merger transparently decompresses *.gz and strips its
        // suffix. Preserve the verified archive bytes and hash with an alias.
        rename { name -> if (name.endsWith(".tar.gz")) "$name.bin" else name }
    }
    into(layout.buildDirectory.dir("generated/embeddedPushAssets/third_party"))
}
android.sourceSets.getByName("main").assets.srcDir(layout.buildDirectory.dir("generated/embeddedPushAssets").get().asFile)
tasks.matching { it.name.startsWith("merge") && it.name.endsWith("Assets") }.configureEach {
    dependsOn(pushNotices, prepareCandidateContract)
}

// F-Droid ABI split: version codes are derived per ABI as base * 10 + abiCode,
// with armeabi-v7a < arm64-v8a < x86_64 as required by fdroiddata.
val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)
android.applicationVariants.configureEach {
    val variant = this
    variant.outputs.forEach { output ->
        val abiVersionCode =
            abiCodes[output.filters.find { it.filterType == "ABI" }?.identifier]
        if (!parkedPlay && abiVersionCode != null) {
            (output as ApkVariantOutputImpl).versionCodeOverride =
                variant.versionCode * 10 + abiVersionCode
        }
    }
}

// A task-backed file dependency: a clean Gradle build cannot resolve an unverified
// local AAR, nor package an untracked developer-only model directory.
val voiceInputsDir = rootProject.layout.buildDirectory.dir("voice-inputs")
val prepareVoiceInputs = tasks.register<Exec>("prepareVoiceInputs") {
    val repository = rootProject.projectDir.parentFile
    workingDir(repository)
    commandLine("python3", repository.resolve("scripts/prepare_voice_inputs.py").absolutePath,
        "--output", voiceInputsDir.get().asFile.absolutePath)
    inputs.file(repository.resolve("scripts/prepare_voice_inputs.py"))
    inputs.dir(repository.resolve("third_party/voice"))
    outputs.dir(voiceInputsDir)
    // Reverify cache/AAR/model hashes at the build boundary, even after a prior build.
    outputs.upToDateWhen { false }
}
val voiceAar = files(voiceInputsDir.map { it.file("sherpa-onnx-2.0.1.aar") }).builtBy(prepareVoiceInputs)
android.sourceSets.getByName("main").assets.srcDir(voiceInputsDir.get().dir("assets").asFile)
tasks.matching { it.name == "preBuild" || it.name.startsWith("merge") && it.name.endsWith("Assets") }.configureEach {
    dependsOn(prepareVoiceInputs)
}

dependencies {
   implementation(voiceAar)
   if (localRuntime) {
       implementation(project(":local-runtime-android"))
   }
   // Open-source C2DM IPC transport, not Firebase SDK/GMS client libraries.
   val replacementEmbeddedPushAar = providers.gradleProperty("embeddedPushAar").orNull
   if (replacementEmbeddedPushAar == null) {
       implementation("org.unifiedpush.android:embedded-fcm-distributor:3.1.0")
   } else {
       // LGPL relinking path: use the recipient's rebuilt Library, without any
       // release-signing secret. A local AAR has no POM, so retain runtime deps.
       val replacement = file(replacementEmbeddedPushAar)
       require(replacement.isFile && replacement.extension == "aar") { "embeddedPushAar must name an existing .aar" }
       implementation(files(replacement))
       implementation("org.jetbrains.kotlin:kotlin-stdlib:2.5.0")
       implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core-jvm:1.11.0")
   }
   implementation("org.unifiedpush.android:connector:3.3.6") {
       // flutter_secure_storage already uses tink-android. The JVM artifact
       // contains the same classes and cannot coexist in an APK.
       exclude(group = "com.google.crypto.tink", module = "tink")
   }
   implementation("com.google.crypto.tink:tink-android:1.24.0")
   testImplementation("junit:junit:4.13.2")
   testImplementation("org.robolectric:robolectric:$robolectricVersion")
   testImplementation("org.json:json:20240303")
   coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

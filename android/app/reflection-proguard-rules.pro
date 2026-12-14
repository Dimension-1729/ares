# The app reaches LocalRuntimeBridge only by Class.forName / getMethod.
# R8 otherwise renames it and the release build reports local Hermes as unsupported.
-keep class com.hermesagent.ares.localruntime.LocalRuntimeBridge { *; }

# Chaquopy's Python inference server resolves this JNI bridge by its class name.
# No ordinary Kotlin call keeps it reachable in release; retain its public ABI.
-keep class com.hermesagent.ares.localprobe.LlamaNative { *; }

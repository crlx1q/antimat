# Preserve Vosk/JNA bindings required for speech recognition in release builds
-keep class org.vosk.** { *; }
-keep class com.sun.jna.** { *; }
-dontwarn com.sun.jna.**

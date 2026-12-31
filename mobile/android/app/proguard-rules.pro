# ProGuard / R8 Keep-Regeln für HA-FoodStock v0.0.6
# mobile_scanner, CameraX und ML Kit arbeiten über Reflection und native Methoden.
# Ohne diese Regeln strippt R8 im Release-Build benötigte Klassen → NPE.

# mobile_scanner (dev.steenbakker)
-keep class dev.steenbakker.mobile_scanner.** { *; }

# AndroidX CameraX
-keep class androidx.camera.** { *; }

# Google ML Kit
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Erhalte Signature- und Annotations-Metadaten (für Reflection-Safety)
-keepattributes Signature
-keepattributes RuntimeVisibleAnnotations

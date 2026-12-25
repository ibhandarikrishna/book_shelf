# The text recognition plugin can use these scripts too. The app only includes
# Hindi, which also knows English letters.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Shrinking breaks its statistics logger, and with it every recognition.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }

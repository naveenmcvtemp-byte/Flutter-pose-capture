# MediaPipe uses JNI and protobuf reflection: keep its classes intact in release (R8) builds.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.protobuf.**
-dontwarn com.google.auto.value.**
-dontwarn javax.annotation.**
-dontwarn javax.lang.model.**
-dontwarn org.checkerframework.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.ai.edge.**
# Flogger (MediaPipe's logger) finds its caller by class name on the stack; renaming
# breaks it ("no caller found on the stack") and crashes model loading.
-keep class com.google.common.flogger.** { *; }
-dontwarn com.google.common.flogger.**

# ProGuard rules for Rhino, NewPipe Extractor, OkHttp, ExoPlayer, and Flutter
-dontwarn java.beans.**
-dontwarn javax.script.**
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
-dontwarn jdk.dynalink.**
-dontwarn javax.annotation.**

-keep class org.schabi.newpipe.extractor.** { *; }
-keep class okhttp3.** { *; }
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
-keep class io.flutter.** { *; }

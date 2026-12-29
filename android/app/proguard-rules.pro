# TradeLink release R8 / ProGuard hardening rules.

# Strip verbose and debug Android logs from release builds (CWE-532).
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# Keep Flutter, Firebase, and biometric reflection entry points intact.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class io.flutter.** { *; }
-keep class com.google.firebase.** { *; }
-keep class androidx.biometric.** { *; }

# Suppress warnings for optional Play Core deferred-components classes
# referenced by Flutter embedding when deferred components are not used.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task

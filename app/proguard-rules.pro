# Kotlinx serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt

# Keep `Companion` object field of serializable classes.
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}

# Keep `serializer()` fields of serializable classes.
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}

# Keep generated `$$serializer` classes for this app.
-keep,includedescriptorclasses class com.agentcode.app.**$$serializer {
    *** STATIC;
}

# Keep `Companion` objects of serializable classes for this app.
-keepclassmembers class com.agentcode.app.** {
    *** Companion;
}

# Keep `serializer()` methods of serializable classes for this app.
-keepclasseswithmembers class com.agentcode.app.** {
    kotlinx.serialization.KSerializer serializer(...);
}

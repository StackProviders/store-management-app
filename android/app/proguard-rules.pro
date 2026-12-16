# Flutter's Gradle plugin adds this file to every release build, beside its own
# rules.

# ONNX Runtime (photo search on the phone, docs/VISUAL_SEARCH.md §8) is native
# code that finds its Java classes by name. R8 sees nobody using them in Java,
# and renames or drops them: the first run of the model then closes the app.
# Neither the library nor the plugin carries this rule. A debug build is not
# shrunk, so it works there without it.
-keep class ai.onnxruntime.** { *; }

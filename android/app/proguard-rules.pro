# Reglas de R8 para el release.
#
# El plugin google_mlkit_text_recognition declara los scripts de
# reconocimiento (chino, devanagari, japones y coreano) como `compileOnly`,
# asi que esas clases no estan en el APK. Sin estas reglas R8 aborta en
# `minifyReleaseWithR8` ("Missing class ...TextRecognizerOptions").

-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# Flutter / embedding
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

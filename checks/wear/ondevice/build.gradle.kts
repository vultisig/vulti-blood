// checks/wear/ondevice.sh puts this beside the app's own modules, in a copy: the released engine and its own tests (android/engine-test) as an
// app, so that they run on Android's runtime, through JNA, on the library under test. Never shipped.
plugins { id("com.android.application") }
android {
    namespace = "com.vulti.ondevice"
    compileSdk = 36
    ndkVersion = "29.0.14206865"
    defaultConfig { applicationId = "org.vulti.blood.ondevice"; minSdk = 30; targetSdk = 36; versionCode = 1; versionName = "1"; ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a") } }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    packaging { jniLibs { useLegacyPackaging = true } }
    lint { checkReleaseBuilds = false }
    sourceSets {
        getByName("main") {
            kotlin.srcDir("../vault/src/main/java/com/vulti/engine")
            kotlin.srcDir("../vault/src/rust/on")
            kotlin.srcDir("../engine-test")
            kotlin.srcDir("../../bindings/kotlin")
            kotlin.srcDir("src")
            manifest.srcFile("AndroidManifest.xml")
            jniLibs.srcDir("libs")
            resources.srcDir("../../i18n")
        }
    }
}
dependencies { implementation("net.java.dev.jna:jna:5.17.0@aar") }

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "vn.familyhug.family_hug.wear"
    compileSdk = 35

    defaultConfig {
        // Must equal the phone app's applicationId AND be signed with the same key,
        // otherwise the Data Layer will not route messages between the two apps.
        applicationId = "vn.familyhug.family_hug"
        minSdk = 30        // Wear OS 3+; product target is Wear OS 4+ (API 33)
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
        ndk { abiFilters += listOf("arm64-v8a") } // ARM64 only
    }

    buildTypes {
        release { isMinifyEnabled = false } // ponytail: enable R8 + rules once the app compiles on a device
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.foundation)
    implementation(libs.compose.icons.core)
    implementation(libs.activity.compose)
    implementation(libs.wear.compose.material)
    implementation(libs.wear.compose.foundation)
    implementation(libs.wear)
    implementation(libs.wear.tiles)
    implementation(libs.wear.protolayout)
    implementation(libs.wear.complications)
    implementation(libs.concurrent.futures)
    implementation(libs.play.wearable)
}

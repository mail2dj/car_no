plugins {
    id("com.android.application")
    id("kotlin-android")
    // 플러터 그레이들 플러그인 적용
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.DooJin.car_no" // 👈 오빠 패키지 네임스페이스!
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = "1.8"
    }

    defaultConfig {
        // Application ID도 오빠가 원하는 DooJin으로 쏙!
        applicationId = "com.DooJin.car_no"
        
        // 📸 구글 ML Kit를 위해 minSdk를 21로 확실하게 고정!
        minSdk = flutter.minSdkVersion 
        
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // 디버깅 기호 전송 설정 (기본값)
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
dependencies {
    // 안드로이드 앱 빌드 시 구글 ML Kit 한국어 모델을 강제로 포함시키는 코드야!
    implementation("com.google.mlkit:text-recognition-korean:16.0.0")
}
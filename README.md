# TrenLink

Prototipo de información al viajero con verificación del tren, seguimiento del trayecto y avisos de megafonía.

| Carpeta | Contenido |
| --- | --- |
| [megafonía](megafonia/) | Consola de grabación, modelos locales y firmware de la sonda Pico 2 W. |
| [visor](visor/) | Visor web en vivo con `scrcpy` para Android (**Usuario**), consola web de **Interventor** (`127.0.0.1:8765`) e **iOS** opcional por AirPlay. |
| [android/](android/) | [AVE Madrid–Granada](docs/ANDROID.md#ave-madridgranada), MZA Cercanías y consola móvil **MZA · Interventor** (USB-OTG → Pico 2 W + LLM local). |
| [ios/](ios/) | App SwiftUI, extensión de Live Activities, paquete Swift y simulador de balizas para macOS. |
| [docs/](docs/) | Guías de compilación y demostración, fuentes de datos y protocolo BLE. |

[Guías de estilo para mockups de Nueva Renfe y Cercanías](docs/estilo/README.md)

## Android

Con JDK 17 y Android SDK 36, ejecuta estos comandos desde la raíz.

```sh
cd android
./gradlew :enruta:assembleDebug :cercanias:assembleDebug :interventor:assembleDebug
```

Los APK se generan en `android/cercanias/build/outputs/apk/debug/cercanias-debug.apk`, `android/enruta/build/outputs/apk/debug/enruta-debug.apk` y `android/interventor/build/outputs/apk/debug/interventor-debug.apk`. [Guion de Android](docs/ANDROID.md) · [Datos del tramo](docs/ANDROID_DATOS.md)

## iOS

En macOS, abre `ios/TrenLink.xcodeproj` con Xcode 16 o posterior. El objetivo mínimo es iOS 17. [Guía de iOS y simulador de balizas](docs/IOS.md) · [Protocolo BLE](docs/BLE_PROTOCOL.md)

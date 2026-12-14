# TrenLink

Prototipo de información al viajero con verificación del tren, seguimiento del trayecto y avisos de megafonía.

| Carpeta | Contenido |
| --- | --- |
| [megafonía](megafonia/) | Consola de grabación, modelos locales y firmware de la sonda Pico 2 W. |
| [android/](android/) | [AVE Madrid–Granada](docs/ANDROID.md#ave-madridgranada) y MZA Cercanías con megafonía TrenLink. |
| [ios/](ios/) | App SwiftUI, extensión de Live Activities, paquete Swift y simulador de balizas para macOS. |
| [docs/](docs/) | Guías de compilación y demostración, fuentes de datos y protocolo BLE. |

[Guías de estilo para mockups de Nueva Renfe y Cercanías](docs/estilo/README.md)

## Android

Con JDK 17 y Android SDK 36, ejecuta estos comandos desde la raíz.

```sh
cd android
./gradlew :enruta:assembleDebug :cercanias:assembleDebug
```

El APK se genera en `android/cercanias/build/outputs/apk/debug/cercanias-debug.apk`. [Guion de Android](docs/ANDROID.md) · [Datos del tramo](docs/ANDROID_DATOS.md)

## iOS

En macOS, abre `ios/TrenLink.xcodeproj` con Xcode 16 o posterior. El objetivo mínimo es iOS 17. [Guía de iOS y simulador de balizas](docs/IOS.md) · [Protocolo BLE](docs/BLE_PROTOCOL.md)

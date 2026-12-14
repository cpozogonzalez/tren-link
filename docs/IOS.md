# TrenLink · iOS (`ios/`)

Réplica nativa en iPhone (**iOS 17+**) equivalente punto por punto a `android/enruta/` (**MZA · En ruta**, AVE 02076 Madrid–Granada), con recepción BLE real tanto de la baliza **Raspberry Pi Pico 2 W** (`megafonia/`) como de la emisión BLE directa desde Android **Interventor** (`LocalBleBroadcaster`), telemetría de **Estado del tren en directo (`TL\x02\x05`)** y **Live Activities / Dynamic Island**.

## Pantallas y funcionamiento

1. **Tu billete**
   - Cabecera con indicador real de señal BLE (`TL\x02` verde si hubo tramas en los últimos 10 s, gris si no hay señal) y acceso al centro de simulaciones.
   - Billete demo AVE 02076 (`07:20 Madrid-Puerta de Atocha → 10:54 Granada`), código QR demo, Coche 5 · Plaza 12A (`DEMO-AVE`).
   - Panel **Avisos** en los 3 idiomas del sistema (**Español**, **Galego**, **日本語**) con botón **Ver historial de avisos** / **Ocultar historial**.
   - Botón **En ruta** para iniciar el seguimiento en vivo.

2. **En ruta**
   - Cabecera simplificada con botón atrás hacia **Tu billete**, insignia `MZA` e indicador real de señal BLE (`TL\x02`).
   - Panel **Avisos** sincronizado con BLE (`TL\x02\x04`), notificaciones del sistema y sincronización automática de velocidad, paradas y retrasos desde las palabras clave del aviso.
   - Mapa vectorial geográfico (`madrid-granada.json`) con **Acercar al tren** / **Ver trayecto**, tarjeta de **Estado del tren en directo (`TL\x02\x05`)** bajo el mapa (ámbar ante parada o incidencia, lila en circulación normal), indicador **En hora** / **+N min**, barra de paradas, **Velocidad · km/h** con etiqueta de estado en directo y lista **Paradas del trayecto** abierta por defecto.
   - Live Update (Live Activity + Dynamic Island) activo automáticamente al iniciar seguimiento y sincronizado en vivo ante cambios de estación (`nextStopIndex`), velocidad y avisos.

## Centro de simulaciones y revisión en App Store / TestFlight

La pantalla principal **En ruta** se mantiene limpia y sin botones de simulación en línea (equivalente a `android/enruta/`), agrupando las herramientas de prueba sin hardware físico **Raspberry Pi Pico 2 W** dentro del modal **Centro de simulaciones** (**Simulaciones** en la cabecera de **Tu billete**, o **Centro de simulaciones (Live Update y avisos)** al pie de **En ruta**):

- **Estado de Live Update y notificaciones**: estado real de `ActivityKit` y `UNUserNotificationCenter`, activación/parada de la Live Activity, acceso a Ajustes de iOS y selector de idioma en vivo (**Español**, **Galego**, **日本語**) coherente en toda la app, widget y notificaciones.
- **Entrega en 5 s (pantalla bloqueada)**: retrasa el lanzamiento 5 segundos con `UNTimeIntervalNotificationTrigger` y tarea en segundo plano para bloquear el iPhone y comprobar la notificación + Live Activity en pantalla bloqueada.
- **Telemetría en directo (`BLE TL0205`)**: 4 presets con salto real de estación (`nextStopIndex`), velocidad, limitación temporal de velocidad (`TSR`) y alerta automática ante incidencia codificados y verificados mediante `PicoV2TrainStatusCodec` (`CRC16-CCITT`).
- **Secuencia guiada completa (4 hitos)**, **6 escenarios de megafonía** y controles rápidos de trayecto.

## Protocolo BLE Pico 2 W y Android Interventor

[PicoV2PAProtocol.swift](../ios/Sources/TrenLinkCore/PicoV2PAProtocol.swift) implementa exactamente el formato definido en `android/shared/es/trenlink/pa/Protocol.kt`:
- **Detección de señal (`TL\x02`)**: cualquier paquete Manufacturer Data `0xFFFF` con prefijo `TL\x02` (desde Pico 2 W o desde `LocalBleBroadcaster` en Android) activa el indicador verde durante 10 s y refresca el escaneo CoreBluetooth periódicamente cada 20 min.
- **Megafonía (`TL\x02\x04`)**: identificador `CRC32` (4 bytes big endian), fragmentación de hasta 125 fragmentos y descompresión **zlib RFC-1950** (`TL6`) para JSON en 3 idiomas (`es`, `gl`, `ja` con fallback a `es`) o texto plano.
- **Estado del tren (`TL\x02\x05`)**: tramas de 15 bytes con `seq`, `state` (`0..5`), `speedKmh`, `delayMinutes`, `flags` (`TSR`, `Túnel`, `Puertas`), `nextStopIndex` y suma **CRC16-CCITT**.

## Abrir en Xcode e instalar en iPhone

```bash
cd ios
xcodegen generate
open TrenLink.xcodeproj
```

El proyecto está configurado con `CODE_SIGN_STYLE = Automatic` y sin Team ID en el repositorio (`DEVELOPMENT_TEAM = ""`). Para instalarlo en tu iPhone con cuenta gratuita de Apple ID: selecciona tu **Personal Team** en **Signing & Capabilities** en ambos targets (`TrenLink` y `TrenLinkLiveActivity`) y pulsa **`⌘R`**.

### Verificación sin firma por línea de comandos
```bash
cd ios
swift test
xcodebuild -project TrenLink.xcodeproj -scheme TrenLink -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project TrenLink.xcodeproj -scheme TrenLink -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

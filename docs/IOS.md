# TrenLink · iOS (`ios/`)

Réplica nativa en iPhone (**iOS 17+**) equivalente punto por punto a `android/enruta/` (**MZA · En ruta**, AVE 02076 Madrid–Granada), con recepción BLE real de la baliza **Raspberry Pi Pico 2 W** (`megafonia/`), telemetría de **Estado del tren en directo (`TL\x02\x05`)** y **Live Activities / Dynamic Island**.

## Pantallas y funcionamiento

1. **Tu billete**
   - Billete demo AVE 02076 (`07:20 Madrid-Puerta de Atocha → 10:54 Granada`), código QR demo, Coche 5 · Plaza 12A (`DEMO-AVE`).
   - Panel **Avisos** en los 3 idiomas del sistema (**Español**, **Galego**, **日本語**) con tarjeta en directo de **Estado del tren** (velocidad, retraso, túnel, limitación, puertas) y botón **Ver historial de avisos** / **Ocultar historial**.
   - Botón **En ruta** para iniciar el seguimiento en vivo.

2. **En ruta**
   - Cabecera con botón atrás hacia **Tu billete**, insignia `MZA` e indicador verde en directo cuando el escaneo BLE está activo (con refresco periódico cada 20 min).
   - Panel **Avisos** sincronizado con la Pico 2 W (`TL\x02\x04` y `TL\x02\x05`), notificaciones del sistema (incluyendo alertas automáticas ante parada / incidencia) y sincronización de velocidad/retraso desde los avisos.
   - Mapa vectorial geográfico (`madrid-granada.json`) con **Acercar al tren** / **Ver trayecto**, indicador **En hora** / **+N min**, barra de paradas, **Velocidad · km/h** con etiqueta de estado en directo y lista desplegable de paradas.
   - Controles de demo: simulación acelerada, **Avanzar a la próxima parada**, **Simular +8 min** / **Quitar retraso**, **Reiniciar** y **Activar / Detener Live Update** (Live Activity + Dynamic Island en iOS).

## Centro de simulaciones y revisión en App Store / TestFlight

La app incluye el botón **Simulaciones** (cabecera de **Tu billete**) y **Centro de simulaciones (Live Update y avisos)** (pantalla **En ruta**) para probar todo el flujo sin hardware físico **Raspberry Pi Pico 2 W**:

- **Estado de Live Update y notificaciones**: estado real de `ActivityKit` y `UNUserNotificationCenter`, activación/parada de la Live Activity, acceso a Ajustes de iOS y selector de idioma en vivo (**Español**, **Galego**, **日本語**) coherente en toda la app, widget y notificaciones.
- **Entrega en 5 s (pantalla bloqueada)**: retrasa el lanzamiento 5 segundos con `UNTimeIntervalNotificationTrigger` y tarea en segundo plano para bloquear el iPhone y comprobar la notificación + Live Activity en pantalla bloqueada.
- **Telemetría en directo (`BLE TL0205`)**: 4 presets (*En marcha 250 km/h*, *Túnel + Limitación +8 min*, *Detenido por incidencia*, *En estación · Puertas abiertas*) codificados y verificados mediante `PicoV2TrainStatusCodec` (`CRC16-CCITT`).
- **Secuencia guiada completa (4 hitos)** y **6 escenarios individuales**: cada escenario codifica y decodifica tramas reales BLE v2 (`0xFFFF` + `TL\x02\x04` + `CRC32` + `TL6` zlib).

## Protocolo BLE Pico 2 W

[PicoV2PAProtocol.swift](../ios/Sources/TrenLinkCore/PicoV2PAProtocol.swift) implementa exactamente el formato definido en `android/shared/es/trenlink/pa/Protocol.kt`:
- **Megafonía (`TL\x02\x04`)**: escaneo CoreBluetooth sobre Manufacturer Data `0xFFFF`, cabecera `TL\x02\x04`, identificador `CRC32` (4 bytes big endian), fragmentación de hasta 125 fragmentos y descompresión **zlib RFC-1950** (`TL6`) para JSON en 3 idiomas (`es`, `gl`, `ja` con fallback a `es`) o texto plano.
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

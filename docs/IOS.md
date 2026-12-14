# TrenLink · iOS (`ios/`)

Réplica nativa en iPhone (**iOS 17+**) equivalente punto por punto a `android/enruta/` (**MZA · En ruta**, AVE 02076 Madrid–Granada), con recepción BLE real de la baliza **Raspberry Pi Pico 2 W** (`megafonia/`) y **Live Activities / Dynamic Island**.

## Pantallas y funcionamiento

1. **Tu billete**
   - Billete demo AVE 02076 (`07:20 Madrid-Puerta de Atocha → 10:54 Granada`), código QR demo, Coche 5 · Plaza 12A (`DEMO-AVE`).
   - Panel **Avisos** en 6 idiomas (**Español**, **Català**, **Euskara**, **Galego**, **Français**, **English**) con botón **Ver historial de avisos** / **Ocultar historial**.
   - Botón **En ruta** para iniciar el seguimiento en vivo.

2. **En ruta**
   - Cabecera `MZA` con indicador verde en directo cuando la escucha BLE está activa.
   - Panel **Avisos** sincronizado con la Pico 2 W y notificaciones de sistema.
   - Mapa vectorial geográfico (`madrid-granada.json`) con **Acercar al tren** / **Ver trayecto**, indicador **En hora** / **+8 min**, barra de paradas, **Velocidad · km/h** y lista desplegable de paradas.
   - Controles de demo: simulación acelerada, **Avanzar a la próxima parada**, **Simular +8 min** / **Quitar retraso**, **Reiniciar** y **Activar / Detener Live Update** (Live Activity + Dynamic Island en iOS).

## Centro de simulaciones y revisión en App Store / TestFlight

La app incluye el botón **Simulaciones** (cabecera de **Tu billete**) y **Centro de simulaciones (Live Update y avisos)** (pantalla **En ruta**) para probar todo el flujo sin necesidad de hardware físico **Raspberry Pi Pico 2 W**:

- **Estado de Live Update y notificaciones**: muestra el estado real de `ActivityKit` y `UNUserNotificationCenter`, permite activar/detener la Live Activity, conceder permisos o abrir Ajustes de iOS y cambiar en directo entre los 6 idiomas.
- **Entrega en 5 s (pantalla bloqueada)**: retrasa el lanzamiento 5 segundos con `UNTimeIntervalNotificationTrigger` y tarea en segundo plano para bloquear el iPhone y ver la notificación + actualización de Live Activity en la pantalla bloqueada.
- **Secuencia guiada completa (4 hitos)**: encadena automáticamente parada en Córdoba, retraso `+8 min` por obras (LTV), cambio de vía en Antequera AV y llegada a Granada cada `4,5 s`.
- **6 escenarios individuales**: cada escenario codifica y decodifica tramas reales BLE v2 (`0xFFFF` + `TL\x02\x04` + `CRC32` + `TL6` zlib) mediante `AVESimulationCatalog` para validar el pipeline extremo a extremo.

## Protocolo BLE Pico 2 W

[PicoV2PAProtocol.swift](../ios/Sources/TrenLinkCore/PicoV2PAProtocol.swift) implementa exactamente el formato definido en `android/shared/es/trenlink/pa/Protocol.kt`:
- Escaneo CoreBluetooth (`withServices: nil`) sobre **Manufacturer Data `0xFFFF`**.
- Cabecera `TL\x02\x04`, identificador `CRC32` (4 bytes big endian), fragmentación de hasta 125 fragmentos y descompresión **zlib RFC-1950** (`TL6`) para JSON multilingüe en 6 idiomas (`es`, `en`, `fr`, `ca`, `eu`, `gl`) o texto plano.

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

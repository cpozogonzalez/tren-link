# TrenLink · iOS (`ios/`)

Réplica nativa en iPhone (**iOS 17+**) equivalente punto por punto a `android/enruta/` (**MZA · En ruta**, tren `02076` Madrid–Granada), estática por defecto y actualizada en tiempo real únicamente al recibir tramas BLE de la baliza **Raspberry Pi Pico 2 W** (`megafonia/`) o de Android **Interventor** (`LocalBleBroadcaster`), junto con **Live Activities / Dynamic Island**.

## Pantallas y funcionamiento

1. **Tu billete**
   - Cabecera con indicador real de señal BLE (`TL\x02` verde si hubo tramas en los últimos 10 s, gris si no hay señal).
   - Billete `02076` (logo oficial vectorial de AVE, `Madrid-Puerta de Atocha → Granada`), código QR, Coche `5` · Plaza `12A` y horarios coherentes con la hora real del dispositivo (`TimelineView(.everyMinute)`).
   - Panel **Avisos** en los 3 idiomas del sistema (**Español**, **Galego**, **日本語**) con botón **Ver historial de avisos** / **Ocultar historial**.
   - Botón **En ruta** para abrir la vista de seguimiento y activar Live Activity.

2. **En ruta**
   - Cabecera con botón atrás hacia **Tu billete**, insignia `MZA` e indicador real de señal BLE (`TL\x02`).
   - Panel **Avisos** sincronizado con BLE (`TL\x02\x04`), notificaciones del sistema y actualización automática de retraso/estado ante palabras clave del aviso.
   - Mapa vectorial geográfico (`madrid-granada.json`) con **Acercar al tren** / **Ver trayecto**, tarjeta de **Estado del tren en directo (`TL\x02\x05`)** bajo el mapa (ámbar ante parada o incidencia, lila en circulación normal), indicador **En hora** / **+N min**, barra de paradas, **Velocidad · km/h** con etiqueta de estado en directo, horarios en tiempo real y lista **Paradas del trayecto** abierta por defecto.
   - Live Update (Live Activity + Dynamic Island) con logo oficial vectorial y horarios coherentes actualizados ante cambios de estación (`nextStopIndex`), velocidad, avisos, idioma y vuelta a primer plano.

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

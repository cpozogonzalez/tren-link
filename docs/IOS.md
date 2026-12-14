# TrenLink · iOS (`ios/`)

Réplica nativa en iPhone (**iOS 17+**) equivalente punto por punto a las aplicaciones Android (**MZA · En ruta** y **MZA Cercanías**), con recepción BLE real de la baliza **Raspberry Pi Pico 2 W** (`megafonia/`) y **Live Activities / Dynamic Island**.

## Experiencias incluidas (2 pestañas)

1. **En ruta (`MZA · En ruta`, AVE 02076 Madrid–Granada)**
   - **Tu billete**: billete demo AVE 02076 (`07:20 Madrid-Puerta de Atocha → 10:54 Granada`), código QR demo, Coche 5 · Plaza 12A (`DEMO-AVE`), panel **Avisos** en 6 idiomas con botón **Ver historial de avisos** y botón **En ruta**.
   - **En ruta**: cabecera `MZA` con indicador verde en directo cuando el receptor BLE está activo, panel **Avisos**, botón **Ver billete**, mapa geográfico vectorial propio (`madrid-granada.json`) con **Acercar al tren** / **Ver trayecto**, indicador de retraso (`En hora` / `+8 min`), barra de paradas, **Velocidad · km/h**, lista de paradas desplegable, simulación acelerada, avance por paradas y control de **Live Update** (Live Activity + Dynamic Island en iOS).

2. **Cercanías (`MZA Cercanías`, Chamartín ↔ Atocha)**
   - **Planificador**: inversión de sentido Chamartín ↔ Atocha, filtros (`Todas`, `Por Sol`, `Por Recoletos`), los 21 trayectos reales (`routes.json`) y botón **Megafonía en vivo**.
   - **Detalle de trayecto**: mapa esquemático (`madrid.webp`) con trazo de línea, tiempos y cronología de paradas.
   - **En el andén**: flujo de 3 pasos (*Este no es tu tren* → *Cambio de vía* → *Este es tu tren*), ocupación de 6 coches con **Solo PMR** (coches 2 y 5) y **Simular subida**, selector de coche, tarjeta de megafonía en 6 idiomas y hoja modal **TrenLink**.
   - **En camino**: seguimiento animado sobre `madrid.webp`, velocidad en vivo con paso por **Obras** (`25 km/h`, `+5 min`), próxima parada, servicios a bordo y **Live Activity / Dynamic Island**.
   - **Megafonía en vivo**: receptor directo BLE de la Pico 2 W con historial y notificaciones en los 6 idiomas (**Español**, **English**, **Français**, **Català**, **Euskara**, **Galego**).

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

# TrenLink · iOS (`ios/`)

Aplicación nativa de iPhone (**iOS 17+**) con paridad visual, de flujo y de protocolo BLE respecto a las aplicaciones Android (**MZA Cercanías** y **MZA · En ruta**), además de integración con **Live Activities / Dynamic Island**, **Always-On Display** y el **Control Center Web** de macOS (`TrenLinkBeaconSim`).

Todo está integrado en **una única app (`TrenLink`)** y una única extensión (`TrenLinkLiveActivity`), ideal para compilar y probar con firma personal gratuita en Xcode sin límite de múltiples apps.

## Experiencias incluidas

1. **MZA Cercanías (`Cercanías`)**
   - Mismo flujo y estética (`#DC1B1F`, tipografía **Cercanías Sans**) que `android/cercanias/`:
     - **Planificador**: inversión Chamartín ↔ Atocha, filtros (`Todas`, `Por Sol`, `Por Recoletos`), los 21 trayectos reales (`routes.json`) y botón **Megafonía en vivo** directo al receptor BLE de la Raspberry Pi Pico 2 W.
     - **Detalle de trayecto**: mapa interactivo (`madrid.webp`) con polilínea, tiempos y cronología de paradas.
     - **En el andén**: flujo de 3 pasos (*Este no es tu tren* → *Cambio de vía* → *Este es tu tren*), ocupación interactiva por los 6 coches con recomendación PMR (`Solo PMR`, coches 2 y 5) y *Simular subida*, tarjeta de megafonía en 6 idiomas y hoja modal de estado TrenLink / Live Activity.
     - **En camino**: seguimiento animado en tiempo real sobre `madrid.webp`, velocidad en vivo con paso por **Obras (25 km/h, +5 min)**, tarjeta de próxima parada, servicios a bordo y sincronización continua con la **Live Activity / Dynamic Island**.

2. **MZA · En ruta — AVE 02076 Madrid–Granada (`En ruta`)**
   - Mismo flujo y estética (`#5B064B`, tipografía **Renfe Sans**) que `android/enruta/`:
     - **Tu billete**: billete demo AVE 02076 (`07:20 Madrid-Puerta de Atocha → 10:54 Granada`), código QR demo, Coche 5 · Plaza 12A (`DEMO-AVE`), panel de **Megafonía BLE en vivo** en 6 idiomas y acceso directo a *Seguir viaje* o *Ver plano del tren*.
     - **En ruta**: mapa vectorial geográfico propio (`madrid-granada.json`) con botón *Acercar al tren* / *Ver trayecto*, simulación acelerada, avance por paradas, simulación de retraso `+8 min` y **Live Activity / Dynamic Island**.
     - **Tu tren (AVE S-103)**: selector interactivo de los 8 coches, planos verticales (`s103_vertical_coche_1..8.webp`) con marcadores en vivo (`WC` / `PMR`: disponible, ocupado, fuera de servicio) y flecha verde de guiado desde la plaza 12A hasta el baño disponible más cercano, vista ampliada y visor horizontal de planos anteriores (`s103_coche_5_plaza.webp` / `s103_coche_1..8.webp`), e indicador de ocupación de cafetería (Coche 4).

3. **Megafonía en vivo (`Megafonía`) & BLE v2 (`Pico 2 W`)**
   - Recepción directa mediante `CoreBluetooth` (`withServices: nil`) de las tramas Manufacturer Data **`0xFFFF`** con cabecera **`TL\x02\x04`**, reensamblado de fragmentos (hasta 125 fragmentos, comprobación **CRC32**) y descompresión **zlib RFC-1950** (`TL6`) compatible bit a bit con `megafonia/pico/main.py`, `megafonia/server.py` y `android/shared/es/trenlink/pa/Protocol.kt`.
   - Subtitulado en los 6 idiomas de la baliza (**Español**, **English**, **Français**, **Català**, **Euskara**, **Galego**), modo pantalla completa de alto contraste y lectura por voz (`AVSpeechSynthesizer`).

4. **BLE · Demo Lab & Control Web Mac (`BLE · Lab`)**
   - Conmutador **Always-On Display** (con detección automática de modelos Pro / política inteligente de notificaciones en pantalla bloqueada), radar CoreBluetooth en vivo, inyector local de paquetes Pico 2 W para pruebas sin hardware, emisor BLE desde un 2º iPhone y compatibilidad con **`TrenLinkBeaconSim` (`http://localhost:8765`)**.

## Compilación y pruebas (`ios/`)

### 1. Generar el proyecto Xcode (sin firma para el repositorio)
```bash
cd ios
xcodegen generate
open TrenLink.xcodeproj
```
El proyecto está configurado con `CODE_SIGN_STYLE = Automatic` y sin Team ID en el repositorio (`DEVELOPMENT_TEAM = ""`). Para instalarlo en un iPhone físico con cuenta gratuita de Apple ID solo tienes que elegir tu **Personal Team** en **Signing & Capabilities** (y ajustar un *Bundle Identifier* único si hiciera falta) en ambos targets (`TrenLink` y `TrenLinkLiveActivity`) y pulsar **`⌘R`** — sin tocar Build Settings.

### 2. Lanzar el Centro de Control Web en macOS (`TrenLinkBeaconSim`)
```bash
cd ios
swift run TrenLinkBeaconSim
```
Abre automáticamente **`http://localhost:8765`** para controlar la Dynamic Island, el Always-On Display y enviar avisos BLE reales hacia el iPhone incluso en Modo Avión con Bluetooth activo.

### 3. Tests y verificación por CLI (sin firma)
```bash
cd ios
swift test
xcodebuild -project TrenLink.xcodeproj -scheme TrenLink -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project TrenLink.xcodeproj -scheme TrenLink -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## Especificación de protocolo
Consulta [docs/BLE_PROTOCOL.md](BLE_PROTOCOL.md) para el formato de tramas, UUIDs GATT y compatibilidad entre dispositivos.

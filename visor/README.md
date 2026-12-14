# Visor de dispositivos · TrenLink

Aplicación web local con el estilo visual de **MZA · TrenLink** para mostrar en directo el teléfono Android del **Usuario** mediante **scrcpy** (streaming H.264 de baja latencia + control táctil y teclado), la **consola web de Interventor** (`http://127.0.0.1:8765/`) integrada en paralelo y, de forma opcional, la pantalla de un **iPhone (iOS)** por **AirPlay**.

## Instalación

Funciona en **Linux** y **macOS** (Apple Silicon e Intel).

### macOS

Instala las herramientas base con Homebrew (`uxplay` es opcional para iOS por AirPlay):

```sh
brew install uv android-platform-tools uxplay
```

Después, desde esta carpeta:

```sh
./install.sh
```

### Linux (Fedora / Ubuntu)

Requiere `uv` y `adb` instalados en el sistema (`uxplay` opcional para iOS por AirPlay). Desde esta carpeta:

```sh
./install.sh
```

El script crea `.venv` con Python 3.12, instala las dependencias (`fastapi`, `uvicorn`, `httpx`) y descarga `scrcpy-server` oficial en `bin/`.

## Arranque

```sh
./start.sh
```

(o directamente `.venv/bin/python server.py`). Abre [http://127.0.0.1:8766](http://127.0.0.1:8766) en Chrome, Edge, Brave, Safari o Firefox reciente (con soporte WebCodecs).

Variables de entorno opcionales:

- `TRENLINK_VISOR_HOST` (por defecto `127.0.0.1`)
- `TRENLINK_VISOR_PORT` (por defecto `8766`)
- `TRENLINK_INTERVENTOR_URL` (por defecto `http://127.0.0.1:8765/`)
- `SCRCPY_VERSION` (por defecto `5.1`)

## Uso en demos

1. **Android · Usuario (`scrcpy`)**:
   - Activa la *Depuración por USB* en el móvil, conéctalo al ordenador y pulsa **Conectar**.
   - Puedes interactuar directamente haciendo clic, arrastrando o usando la rueda del ratón sobre la pantalla, además de los botones de **Atrás**, **Inicio**, **Apps** y **Pantalla**.
2. **Interventor (Consola web `http://127.0.0.1:8765/`)**:
   - Se muestra integrada junto al móvil del usuario (arranca `megafonia/.venv/bin/python megafonia/server.py`).
   - Se puede ocultar o mostrar desde la barra superior, recargar o abrir en pestaña aparte.
3. **iOS (opcional, solo AirPlay)**:
   - Activa el botón **+ iOS** en la barra superior.
   - Requiere `uxplay` instalado (`sudo dnf install uxplay` en Fedora o `brew install uxplay` en macOS).
   - Pulsa **Iniciar AirPlay (TrenLink iOS)** y desde el Centro de control del iPhone selecciona **Duplicar pantalla → TrenLink iOS**.
3. **Modo Presentación**: oculta los controles secundarios y proyecta los marcos sobre el degradado corporativo de TrenLink a pantalla completa.

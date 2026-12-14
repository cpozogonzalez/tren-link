# Visor de dispositivos · TrenLink

Aplicación web local con el estilo visual de **MZA · TrenLink** para mostrar en directo uno o dos teléfonos Android (**Usuario** e **Interventor**) mediante **scrcpy** (streaming H.264 de baja latencia + control táctil y teclado) y, de forma opcional, la pantalla de un **iPhone (iOS)**.

## Instalación

Requiere `uv` y `adb` instalados en el sistema. Desde esta carpeta:

```sh
./install.sh
```

El script crea `.venv` con Python 3.12, instala las dependencias (`fastapi`, `uvicorn`) y descarga `scrcpy-server` oficial en `bin/`.

## Arranque

```sh
.venv/bin/python server.py
```

Abre [http://127.0.0.1:8766](http://127.0.0.1:8766) en Chrome, Edge, Brave o Firefox reciente (con soporte WebCodecs).

Variables de entorno opcionales:

- `TRENLINK_VISOR_HOST` (por defecto `127.0.0.1`)
- `TRENLINK_VISOR_PORT` (por defecto `8766`)
- `SCRCPY_VERSION` (por defecto `5.1`)

## Uso en demos

1. **Android · Usuario (obligatorio)** y **Android · Interventor (opcional / 2.º móvil)**:
   - Activa la *Depuración por USB* en cada móvil y conéctalo al ordenador.
   - Si hay dos teléfonos conectados, el visor muestra automáticamente ambos paneles. También puedes activar o ocultar el panel **Interventor** desde la barra superior.
   - Puedes interactuar directamente haciendo clic, arrastrando o usando la rueda del ratón sobre cada pantalla, además de los botones de **Atrás**, **Inicio**, **Apps** y **Pantalla**.
2. **iOS (opcional, solo AirPlay)**:
   - Activa el botón **+ iOS** en la barra superior.
   - Requiere `uxplay` instalado (`sudo dnf install uxplay` en Fedora o `brew install uxplay` en macOS).
   - Pulsa **Iniciar AirPlay (TrenLink iOS)** y desde el Centro de control del iPhone selecciona **Duplicar pantalla → TrenLink iOS**.
3. **Modo Presentación**: oculta los controles secundarios y proyecta los marcos sobre el degradado corporativo de TrenLink a pantalla completa.

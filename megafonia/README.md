# Megafonía en vivo

El portátil ejecuta [Whisper small](https://huggingface.co/Systran/faster-whisper-small) en CPU int8 y [Gemma 3 4B Instruct](https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF) en Q4_K_M. Para traducir usa [NLLB 600M INT8](https://huggingface.co/JustFrederik/nllb-200-distilled-600M-ct2-int8) y plantillas para salidas con vía asignada. La Pico 2 W recibe el texto publicado por USB y lo repite por radio.

## Consola

Desde esta carpeta, con uv, curl, CMake y compilador C++ instalados, ejecuta una vez `./install.sh`. Descarga aproximadamente 3,6 GB de modelos y comprueba su integridad. Para arrancar ejecuta `.venv/bin/python server.py`. En Fedora también puedes usar este servicio temporal de usuario.

```sh
systemd-run --user --unit=trenlink-pa --collect --working-directory="$PWD" "$PWD/.venv/bin/python" server.py
```

Abre [la consola del interventor](http://127.0.0.1:8765) en el portátil y permite el micrófono. Graba hasta 30 segundos y pulsa **Terminar**. Revisa la transcripción y la propuesta, corrige el texto o ajusta las reglas y pulsa **Aplicar reglas**. Revisa español, catalán, euskera, gallego, francés e inglés con el selector. Cada corrección manual afecta al idioma visible. Para regenerar los seis, edita la transcripción y pulsa **Aplicar reglas**. **Enviar al móvil** publica las seis versiones juntas. En pantalla completa pulsa espacio para empezar y terminar, y Escape para revisar. El envío automático es opcional y se detiene si cambian las cifras. Los modelos pueden confundir estaciones y números.

La consola escucha en el portátil, en 127.0.0.1:8765. El audio se procesa en memoria. La Pico difunde el último texto durante 90 segundos mediante TrenLink. La difusión es pública. **Retirar** detiene nuevas entregas. Los avisos ya recibidos continúan en el historial del móvil. Para parar el servicio temporal usa `systemctl --user stop trenlink-pa`.

Las [reglas de redacción](reglas.txt) se aplican al español antes de traducir. La consola cuenta los tokens del prompt completo con Gemma y reserva 224 de 4096 para responder. Si se supera el límite, pide abreviar. Se admiten 180 caracteres por idioma. Revisa las seis versiones antes de emitir, especialmente las negaciones, causas y estaciones. Los controles automáticos solo detectan algunas discrepancias.

La [consola del interventor](http://127.0.0.1:8765) también cuenta con soporte acelerado en **macOS (Apple Silicon · M1/M2/M3/M4)** usando **Apple Metal GPU**:

- **Gemma 3 4B (`llama.cpp`)**: descarga automática de capas en GPU Metal (`n_gpu_layers=-1`, `flash_attn=True`).
- **Whisper Small**: en Apple Silicon usa `whisper.cpp` con GPU Metal (`models/ggml-small-q8_0.bin`) decodificando el audio en memoria vía `PyAV` (sin archivos temporales ni `ffmpeg` externo) y con respaldo en `mlx-whisper` o `faster-whisper`.
- **NLLB 600M INT8 (`ctranslate2`)**: ejecución nativa `arm64` con ajuste automático a los núcleos de rendimiento (`hw.perflevel0.physicalcpu`).
- **Sonda Pico 2 W por USB en macOS**: usa el puerto `/dev/cu.usbmodem*` (evitando `/dev/tty.*`) para evitar bloqueos al abrir el puerto serie.

```sh
cd megafonia
./install-macos.sh   # instala .venv con Metal GPU y descarga modelos (~3,9 GB)
./start-macos.sh     # arranca http://127.0.0.1:8765 con aceleración Metal
```

Variables opcionales: `TRENLINK_ASR` (`auto`, `metal`, `mlx`, `cpu`), `TRENLINK_GPU_LAYERS` (`-1` por defecto en Metal, `0` para solo CPU) y `TRENLINK_PORT` (`8765` por defecto).

## Android

En MZA En ruta, abre el billete Madrid–Granada y concede permisos de dispositivos cercanos y notificaciones. El servicio de escucha permanece en primer plano con un indicador silencioso, incluso al bloquear el móvil. La Live Update y las alertas de alta importancia tienen canales independientes. El sonido, la vibración y la ventana emergente dependen de los ajustes del dispositivo. Si fuerzas el cierre, vuelve a abrir la app. Cada emisión lleva un campo adicional `_id` para distinguir dos envíos del mismo texto. Los fragmentos repetidos de una misma emisión se agrupan.

En MZA Cercanías abre **Megafonía en vivo** y concede los permisos. La escucha de TrenLink comienza al entrar en la pantalla. Pulsa el nombre del idioma para cambiar los subtítulos, el historial y la notificación. La selección se guarda en el móvil. El primer inicio usa el idioma del sistema si está disponible y español en los demás casos. Conecta la Pico al portátil por USB y mantén abierta la vista de recepción durante el pitch. La aplicación agrupa las repeticiones de un mismo paquete. Pulsa **Parar** para terminar la escucha y **Escuchar TrenLink** para reanudarla.

## Sonda Pico 2 W

La placa de la demo ya está programada. Para otra placa instala el UF2 de MicroPython para RPI_PICO2_W mediante BOOTSEL. Con la consola parada y después de respaldar el main.py existente, ejecuta desde esta carpeta:

```sh
.venv/bin/mpremote connect /dev/ttyACM0 fs cp pico/main.py :main.py
.venv/bin/mpremote connect /dev/ttyACM0 reset
```

El backend busca el USB CDC 2e8a:0005, comprueba el saludo TL? y espera TL2. Envía PA, espacio, CRC32 big endian y paquete multilingüe en hexadecimal, seguido de salto de línea. La placa confirma con OK. STOP retira el aviso.

El broadcast de megafonía v2 usa Manufacturer Data 0xFFFF. Después del identificador vienen TL, versión 02, tipo 04, CRC32 de cuatro bytes, índice desde cero, total y hasta 14 bytes de datos. El paquete lleva el prefijo ASCII TL6 y un objeto JSON UTF-8 comprimido con zlib, con claves es, ca, eu, gl, fr y en. Máximo 125 fragmentos y 1750 bytes. Cada fragmento se anuncia durante unos 120 ms y la secuencia se repite 90 segundos. Android valida el CRC antes de mostrar el aviso. El CRC comprueba integridad y los anuncios admiten lectura pública. La integración de esta extensión corresponde a Android.

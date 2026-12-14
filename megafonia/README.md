# Megafonía en vivo

El portátil ejecuta [Whisper base](https://huggingface.co/Systran/faster-whisper-base) en CPU int8 y [Qwen 2.5 1.5B Instruct](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF) en Q4_K_M. La Pico 2 W recibe el texto publicado por USB y lo repite por radio.

## Consola

Desde esta carpeta, con uv, curl, CMake y compilador C++ instalados, ejecuta una vez `./install.sh`. Descarga aproximadamente 1,3 GB de modelos y comprueba su integridad. Para arrancar ejecuta `.venv/bin/python server.py`. En Fedora también puedes usar este servicio temporal de usuario.

```sh
systemd-run --user --unit=trenlink-pa --collect --working-directory="$PWD" "$PWD/.venv/bin/python" server.py
```

Abre [la consola del interventor](http://127.0.0.1:8765) en el portátil y permite el micrófono. La consola muestra la IP de la red. Graba hasta 30 segundos y pulsa **Terminar**. Revisa la transcripción y la propuesta, corrige el texto o ajusta las reglas y pulsa **Aplicar reglas**. **Enviar al móvil** publica el texto visible. En pantalla completa pulsa espacio para empezar y terminar, y Escape para revisar. El envío automático es opcional y se detiene si cambian las cifras. Los modelos pueden confundir estaciones y números.

La consola solo escucha en loopback. Los viajeros leen por HTTP el último texto durante 90 segundos en `http://IP:8766/latest`. El audio se procesa en memoria. Usa una red local de demostración con acceso al puerto TCP 8766. La difusión es pública, sin autenticación. **Retirar** detiene nuevas entregas. Los avisos ya recibidos continúan en el historial del móvil. Para parar el servicio temporal usa `systemctl --user stop trenlink-pa`.

## Android

En MZA Cercanías abre **Megafonía en vivo** y concede los permisos. Con el teléfono y el portátil en la misma red, escribe la IP privada, sin puerto, y pulsa **Wi-Fi**. Para probar la radio pulsa **TrenLink** con la Pico conectada al portátil. Elige un canal por vez. Mantén abierta la vista de recepción durante el pitch. La aplicación agrupa los avisos consecutivos idénticos. Pulsa **Parar** para terminar la escucha.

## Sonda Pico 2 W

La placa de la demo ya está programada. Para otra placa instala el UF2 de MicroPython para RPI_PICO2_W mediante BOOTSEL. Con la consola parada y después de respaldar el main.py existente, ejecuta desde esta carpeta:

```sh
.venv/bin/mpremote connect /dev/ttyACM0 fs cp pico/main.py :main.py
.venv/bin/mpremote connect /dev/ttyACM0 reset
```

El backend busca el USB CDC 2e8a:0005, comprueba el saludo TL? y espera TL2. Envía PA, espacio, CRC32 big endian y texto UTF-8 en hexadecimal, seguido de salto de línea. La placa confirma con OK. STOP retira el aviso.

El broadcast de megafonía v2 usa Manufacturer Data 0xFFFF. Después del identificador vienen TL, versión 02, tipo 04, CRC32 de cuatro bytes, índice desde cero, total y hasta 14 bytes de texto. Máximo 32 fragmentos y 448 bytes. Cada fragmento se anuncia durante unos 180 ms y la secuencia se repite 90 segundos. Android valida el CRC antes de mostrar el aviso. El CRC comprueba integridad y los anuncios admiten lectura pública. La integración de esta extensión corresponde a Android.

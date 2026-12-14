# TrenLink · M1 · Equipo 1

[Maqueta sin conexión](TrenLink-M1.html) · [PDF](TrenLink-M1.pdf) · [One-pager consolidado](../OnePager_TrenLink_revisado.md)

En el HTML, pulsa el teléfono, los botones o las flechas del teclado. El recorrido sigue el billete y los cinco escenarios de DEMO_SCENARIOS en megafonia/protocol.py que usa la ruta /demo de megafonia/server.py.

Las capturas proceden de Android En Ruta 0.10.0, en un emulador Android 16 sin red. En una copia temporal se ralentizó el reloj y se pasaron las tramas generadas por encode_train_status y build_pa_frames al decodificador de la app. La interfaz y las notificaciones son las de la app. La prueba no verifica la transmisión por radio. El historial cierra el recorrido porque el contador del mapa aún marca dos minutos al recibir el aviso final.

La Live Activity de iOS procede de docs/img/captura-ios-live-activity.jpg y muestra una prueba distinta en francés. El aviso de transbordo del recorrido actual es el de Android.

Para regenerar los archivos desde las capturas, ejecuta `uv run --no-project --with playwright python generar_m1.py` con Chromium de Playwright instalado o con CHROME apuntando a su ejecutable.

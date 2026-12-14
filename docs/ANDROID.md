# MZA Cercanías · TrenLink

Android 8 o posterior. El paquete independiente `es.trenlink.cercanias` lleva firma de desarrollo y puede convivir con la app comercial. La aplicación funciona en modo avión.

## Recepción real

Abre **Megafonía en vivo** desde la portada para escuchar la [sonda TrenLink](../megafonia/README.md). El guion siguiente describe el simulador de viaje.

## Guion para el pitch

1. Elige **Por Sol → C-3** o **Por Recoletos → C-2**. La doble flecha intercambia Atocha y Chamartín. El mapa y las paradas muestran el tramo elegido. Consulta [DATOS.md](ANDROID_DATOS.md) para los 21 ejemplos y las particularidades de la C-1 y los enlaces C-8.
2. Pulsa **Seguir trayecto** y permite las notificaciones. Entra otro tren antes del tuyo. Pulsa **Simular cambio de vía** y después **Detectar mi tren**. Solo se muestra la ocupación si coincide la identificación del tren.
3. Estás frente al coche 3. El 5 tiene un 22 % de ocupación. Pulsa **Simular subida** para que el 2 pase a ser el más libre. Toca cualquier coche para cambiar tu posición. Pulsa de nuevo **Simular subida** y alterna **Solo PMR** para comparar la recomendación general y la de acceso adaptado.
4. Abre **Megafonía**, pulsa **Recibir locución**. El historial conserva el origen y la hora. El selector cambia los subtítulos entre español, catalán, euskera, gallego, francés e inglés. Pulsa la insignia verde **TrenLink** para simular una interrupción. Los avisos ya recibidos siguen disponibles.
5. Pulsa **Ya estoy a bordo**. El viaje dura 40 o 60 segundos. Pulsa **Pausar** y **Obras** para mantener el aviso de limitación a 25 km/h mientras enseñas la pantalla de bloqueo. Toca el panel negro para ver las paradas y la fila de ocupación para abrir los servicios. **Continuar** reanuda el viaje y **Siguiente parada** permite saltar al próximo punto.
6. **Terminar** vuelve al planificador y retira el aviso del sistema.

## Alcance técnico

El catálogo procede del GTFS. El reloj, los trenes detectados, las vías, los seis coches, la accesibilidad, las obras y los sensores son ejemplos. El mapa local une las estaciones mediante tramos esquemáticos. Cartografía © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [OpenFreeMap](https://openfreemap.org/) y [OpenMapTiles](https://openmaptiles.org/).

`Beacon.kt` produce muestras de ocupación. `Journey.receiveTranscript(Notice)` recibe un identificador, la hora, el transporte y seis textos preparados para el simulador. Megafonía en vivo recibe por radio las seis traducciones generadas en el portátil. El historial es temporal. La simulación se actualiza mientras viva el proceso. Android puede suspenderla en segundo plano. La notificación de progreso solicita [Live Updates](https://developer.android.com/develop/ui/views/notifications/live-update) en Android 16. La promoción y la visibilidad en el bloqueo dependen del sistema y los ajustes.

## Referencia visual y comprobación

Se inspeccionó el paquete local 4.9.2, base SHA-256 `ddc74de67ce866d41a5721d28159309446314a5f511ad664d4e437c5532e0363`. El proveedor Android de REA no tenía el JAR de JADX MCP, por lo que se usó JADX local. La extracción de recursos terminó y la de código indicó 207 errores. No se generó un ID de evidencia REA. No se ejecutó el original.

Los recursos `tutorial_schedules_block4.png`, `tutorial_schedules_block5.png` y `tutorial_seguimiento.json` guiaron el diseño y los movimientos. Se reutilizan Cercanías Sans, el símbolo y vectores para la presentación interna. La entrada de información usa la curva de opacidad de 10 fotogramas a 30 fps del tutorial. Las transiciones entre pantallas y las interacciones nuevas son reconstrucciones. No se ha comprobado una equivalencia fotograma a fotograma.

Desde `android/`, con JDK 17 y SDK 36, ejecuta `./gradlew :cercanias:assembleDebug :cercanias:assembleDebugAndroidTest`. El instrumento CheckDemo comprueba identificación, pérdida de señal, textos, progreso, limitación y selección de coche para todas las rutas.

Instala el APK principal y el de androidTest en el emulador y ejecuta `adb shell am instrument -w es.trenlink.cercanias.test/es.trenlink.cercanias.CheckDemo`. Se validaron 1.261 estados en la compilación final. Se comprobó visualmente la notificación de progreso y la pantalla bloqueada en API 36. La imagen 36.1 tuvo fallos de SurfaceFlinger y no se verificó la promoción en la barra de estado.

## Tarjeta de viaje 1.0.2

El aviso compacto muestra la línea, la vía o la cuenta atrás y el mensaje prioritario. Despliégalo para ver la dirección al coche recomendado en el andén o el diagrama de paradas, la llegada y los servicios durante el viaje. Cuando el sistema permite promocionar avisos, se usa Live Update nativa con puntos de parada. En la insignia TrenLink puedes elegir **Tarjeta TrenLink** para ver el diseño personalizado en su lugar. Si Android no permite la promoción se usa automáticamente la tarjeta personalizada. El ajuste dura hasta que termina el proceso.

## AVE Madrid–Granada

El módulo `enruta` abre el billete de demostración del AVE 02076, coche 5, plaza 12A. El horario de referencia se tomó del viaje `0207612026-10-25` de los datos abiertos de Renfe de larga distancia. Sale de Madrid a las 07:20 y llega a Granada a las 10:54. El mapa usa un trazado aproximado desde Córdoba.

1. Abre **MZA · En ruta** y permite los dispositivos cercanos y las notificaciones. El billete inicia la escucha de TrenLink.
2. Elige el idioma junto a **Avisos**. Desde la [consola](../megafonia/README.md) envía «Próxima parada, Córdoba». El aviso aparece en el billete y como notificación ampliable. Pulsa **Ver historial de avisos** para consultar los recibidos durante la sesión. Abre **En ruta** para consultar el progreso del viaje.
3. La Live Update se activa al abrir el billete con permisos. Cada aviso de TrenLink actualiza el seguimiento y genera una notificación independiente. El servicio de escucha continúa en segundo plano hasta que fuerces el cierre. La promoción depende de Android.

Desde `android/` ejecuta `./gradlew :enruta:assembleDebug` e instala `enruta/build/outputs/apk/debug/enruta-debug.apk`.

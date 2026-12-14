# Borrador de esquema de presentación — TrenLink

**Equipo 1 · Hackathon Renfe**  
**Extensión prevista:** 1 portada + 8 diapositivas de contenido (9 páginas en total)  
**Formato al preparar cada página, incluida la portada:** 2304 × 960 píxeles  
**Formato de entrega:** PowerPoint; cualquier vídeo deberá estar incrustado en el archivo, sin enlaces ni dependencias externas.  
**Estado:** índice y contenido sugerido; todavía no es la presentación final.

> **Mensaje central:** TrenLink añade a la Nueva App de Renfe un canal local de avisos por Bluetooth BLE para mantener informados a los viajeros cuando falla o se satura la conexión.

**Tiempo total: 5 minutos.** Portada y reto, 30 s. Problema y viajeros, 50 s. Propuesta y recorrido del aviso, 55 s. Demo grabada, 75 s. Valor, 45 s. Piloto y cierre, 45 s.

## Índice de las ocho diapositivas de contenido

1. [Reto y oportunidad](#1-reto-y-oportunidad)
2. [El problema: el aviso puede no llegar](#2-el-problema-el-aviso-puede-no-llegar)
3. [A quién queremos ayudar](#3-a-quién-queremos-ayudar)
4. [La propuesta: avisos locales por BLE](#4-la-propuesta-avisos-locales-por-ble)
5. [Cómo lo recibe el viajero](#5-cómo-lo-recibe-el-viajero)
6. [La demo funcional M3](#6-la-demo-funcional-m3)
7. [Valor para viajeros y Renfe](#7-valor-para-viajeros-y-renfe)
8. [Datos, validación y piloto](#8-datos-validación-y-piloto)

---

## Portada (no cuenta entre las ocho diapositivas de contenido)

**Objetivo:** identificar el equipo y presentar la promesa de TrenLink.

- Equipo 1 · Hackathon Renfe.
- Título sugerido: **«TrenLink: confianza en cada kilómetro, incluso sin cobertura».**
- Subtítulo: canal local de avisos por BLE para la Nueva App de Renfe.

**Apertura oral:** «El tren se detiene entre dos estaciones. Llevas auriculares y, cuando te los quitas, el aviso ya ha terminado. ¿Cómo te enteras de qué ha pasado si tampoco tienes cobertura?»

La demo de la diapositiva 6 retoma esta escena en vídeo.

## 1. Reto y oportunidad

**Objetivo:** presentar el reto que abordamos y delimitar el foco inicial.

- Equipo 1 · Reto 01: informar mejor; Reto 03: incluir a más personas.
- Foco inicial: larga distancia.
- ¿Por qué ahora? El viajero ya consulta su billete en el móvil. Ese mismo gesto puede darle acceso al último aviso incluso cuando falla la red.
- Oportunidad: añadir un canal local que mantenga los avisos disponibles cuando falla la conexión.

**Visual sugerido:** canales de información actuales y una nueva vía BLE a bordo.

## 2. El problema: el aviso puede no llegar

**Objetivo:** explicar por qué la información oportuna importa, especialmente ante una incidencia.

- En túneles, tramos rurales o momentos de saturación, la conexión móvil puede fallar y las apps dejar de actualizarse.
- Sin información clara y a tiempo, aumenta la incertidumbre y se debilita la confianza del viajero.
- Auriculares, ruido, dificultades auditivas o el idioma pueden dificultar la comprensión de la megafonía.

**Visual sugerido:** un trayecto con zonas sin cobertura y un aviso de incidencia que no llega al móvil.

## 3. A quién queremos ayudar

**Objetivo:** mostrar un foco concreto y el alcance que podría tener después.

- Viajeros a bordo de un tren de larga distancia.
- Personas con auriculares, personas con dificultades auditivas y visitantes que necesitan recibir el aviso en su idioma.
- Mención breve al cierre: el mismo canal podría aplicarse en Cercanías y estaciones.

**Visual opcional:** ilustrar quién oye la megafonía y a quién ayuda leer el mismo aviso. Quien se quedó dormido puede consultarlo al despertar. Quien viaja sin móvil sigue contando con la megafonía, las pantallas y el personal. Usar cifras de larga distancia solo con una fuente que mida el fenómeno descrito. Los perfiles se solapan y el porcentaje que pierde un aviso sigue por validar.

## 4. La propuesta: avisos locales por BLE

**Objetivo:** dejar clara la diferenciación frente a las notificaciones que dependen de Internet.

- Las balizas a bordo emiten el aviso mediante un broadcast de Bluetooth de bajo consumo (BLE).
- La app cercana recibe el mensaje y genera una notificación local, sin depender de datos móviles, Internet o Wi-Fi.
- Se necesita Bluetooth activo, la app compatible y los permisos correspondientes.
- Es una vía adicional: complementa la megafonía, las pantallas, al personal ferroviario y a los canales conectados.

**Visual sugerido:** comparación sencilla entre aviso por red y aviso local por BLE.

## 5. Cómo lo recibe el viajero

**Objetivo:** explicar el recorrido del aviso sin tecnicismos innecesarios.

1. Se genera un aviso operativo o de megafonía.
2. Una baliza lo emite por BLE desde el tren.
3. La Nueva App de Renfe, en su experiencia **En Ruta**, recibe el mensaje y muestra una notificación local.
4. El aviso puede mostrarse como texto claro y en el idioma seleccionado.

- El broadcast BLE no es una push enviada por un servidor: la app recibe el mensaje y crea el aviso en el móvil.
- Usar el esquema de larga distancia para seguir el aviso desde su emisión a bordo hasta el móvil del viajero.

**Idea visual para esta diapositiva:** [cómo funciona TrenLink a bordo de un tren de larga distancia](trenlink-ble-larga-distancia-generico.html).  
**Visual sugerido:** tren → baliza BLE → móvil con la pantalla En Ruta.

## 6. La demo funcional M3

**Objetivo:** demostrar que el camino local por BLE es posible.

- El portátil prepara y revisa la transcripción del aviso y genera versiones en seis idiomas.
- Una Raspberry Pi Pico 2 W emite el mensaje por BLE.
- La app demo Android lo recibe y muestra una notificación, incluso con los datos móviles y el Wi-Fi desactivados.


**Guion del vídeo que se incrustará en la diapositiva (unos 75 s en total)**

1. El tren de alta velocidad se detiene en plena vía. Abrir con [Tren Renfe de alta velocidad detenido.gif](<recursos/Tren Renfe de alta velocidad detenido.gif>).
2. Dentro del tren, la viajera lleva auriculares y se pierde el aviso de megafonía. Continuar con [Viñetas de viaje en tren con Renfe.gif](<recursos/Viñetas de viaje en tren con Renfe.gif>).
3. Pasar a la grabación de la demo. Mostrar el panel del interventor mientras revisa y envía el aviso. En el móvil de la viajera, mostrar datos y Wi-Fi desactivados y Bluetooth activo. Mantener el plano hasta que aparezca la notificación y abrirla para leer qué ocurre. Si la grabación lo permite, enseñar el mismo mensaje en otro idioma en un segundo móvil. Medir el tiempo entre envío y recepción en una toma continua.

## 7. Valor para viajeros y Renfe

**Objetivo:** resumir el beneficio y cómo comprobar si la propuesta funciona.

- Más tranquilidad cuando ocurre una incidencia y no hay conexión.
- Una alternativa visual y multilingüe para personas que pueden perderse el anuncio.
- Apoyo a interventores y otros canales; no sustituye al personal ni a la megafonía.
- Posibilidad de unificar y registrar avisos para análisis, si se integra con las fuentes operativas.

La experiencia del viajero es la prioridad. Para operaciones y eficiencia, la oportunidad es que el interventor publique una sola vez y los canales compartan el mismo texto. La integración con su herramienta habitual está por validar. La confianza del viajero y el incentivo para usar la app son beneficios esperados alineados con los objetivos de Renfe. El tiempo de recepción sí se puede observar en la demo.

## 8. Datos, validación y piloto

**Objetivo:** cerrar con lo que falta comprobar y la ayuda que se necesita.

- **Fuentes para estudiar:** Renfe Open Data (GTFS/GTFS-RT), datos de Adif sobre limitaciones de velocidad y listados de intervención/Sertren.
- **Pendiente:** validar acceso, formato y actualización de las fuentes e integración con En Ruta y PlayRenfe.
- Probar alcance BLE por coche, recepción en segundo plano, permisos y fiabilidad de los mensajes y traducciones.
- Empezar con un piloto en un trayecto de larga distancia. Medir recepción y alcance por coche y comprobar con viajeros si entienden qué ha ocurrido.
- Después del piloto, valorar la integración con el sistema de incidencias y el acceso web por Wi-Fi a bordo para quien viaje sin la app. Mencionar estaciones como posible extensión al cerrar.

**Ayuda que pedir a mentores:** contactos y validación de fuentes operativas, condiciones técnicas a bordo y diseño de un piloto medible.

---

**Cierre sugerido:** *«TrenLink no sustituye los canales que ya existen: añade una vía local para que el aviso también llegue cuando la conexión no acompaña».*

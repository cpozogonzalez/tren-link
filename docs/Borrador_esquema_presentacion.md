# Borrador de esquema de presentación — TrenLink

**Equipo 1 · Hackathon Renfe**  
**Extensión prevista:** 1 portada + 8 diapositivas de contenido (9 páginas en total)  
**Formato al preparar cada página, incluida la portada:** 2304 × 960 píxeles  
**Formato de entrega:** PowerPoint; cualquier vídeo deberá estar incrustado en el archivo, sin enlaces ni dependencias externas.  
**Estado:** índice y contenido sugerido; todavía no es la presentación final.

> **Mensaje central:** TrenLink añade a la Nueva App de Renfe un canal local de avisos por Bluetooth BLE para mantener informados a los viajeros cuando falla o se satura la conexión.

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

**Visual sugerido:** un AVE S-103 y un móvil con un aviso recibido a bordo.

## 1. Reto y oportunidad

**Objetivo:** presentar el reto que abordamos y delimitar el foco inicial.

- Equipo 1 · Reto 01: informar mejor; Reto 03: incluir a más personas.
- Foco inicial: larga distancia.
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

**Visual sugerido:** tres situaciones de viaje: auriculares, barrera auditiva y barrera de idioma.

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
- El Wi-Fi local queda como vía alternativa de demostración.

**Visual sugerido:** desactivar los datos móviles y el Wi-Fi, mantener Bluetooth activo y emitir un aviso. Medir desde que el interventor pulsa enviar hasta que aparece la notificación.

## 7. Valor para viajeros y Renfe

**Objetivo:** resumir el beneficio y cómo comprobar si la propuesta funciona.

- Más tranquilidad cuando ocurre una incidencia y no hay conexión.
- Una alternativa visual y multilingüe para personas que pueden perderse el anuncio.
- Apoyo a interventores y otros canales; no sustituye al personal ni a la megafonía.
- Posibilidad de unificar y registrar avisos para análisis, si se integra con las fuentes operativas.

La confianza del viajero y el incentivo para usar la app son beneficios esperados alineados con los objetivos de Renfe. El tiempo de recepción sí se puede observar en la demo.

## 8. Datos, validación y piloto

**Objetivo:** cerrar con lo que falta comprobar y la ayuda que se necesita.

- **Fuentes para estudiar:** Renfe Open Data (GTFS/GTFS-RT), datos de Adif sobre limitaciones de velocidad y listados de intervención/Sertren.
- **Pendiente:** validar acceso, formato y actualización de las fuentes e integración con En Ruta y PlayRenfe.
- Probar alcance BLE por coche, recepción en segundo plano, permisos y fiabilidad de los mensajes y traducciones.
- Empezar con un piloto en un trayecto de larga distancia.

**Ayuda que pedir a mentores:** contactos y validación de fuentes operativas, condiciones técnicas a bordo y diseño de un piloto medible.

---

**Cierre sugerido:** *«TrenLink no sustituye los canales que ya existen: añade una vía local para que el aviso también llegue cuando la conexión no acompaña».*

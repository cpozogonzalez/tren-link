# Borrador de esquema de presentación — TrenLink

**Equipo 1 · Hackathon Renfe**  
**Extensión prevista:** 8 diapositivas  
**Formato al preparar las diapositivas:** 2304 × 960 píxeles cada una  
**Estado:** índice y contenido sugerido; todavía no es la presentación final.

> **Mensaje central:** TrenLink añade a la Nueva App de Renfe un canal local de avisos por Bluetooth BLE para mantener informados a los viajeros cuando falla o se satura la conexión.

## Índice

1. [TrenLink: confianza incluso sin cobertura](#1-trenlink-confianza-incluso-sin-cobertura)
2. [El problema: el aviso puede no llegar](#2-el-problema-el-aviso-puede-no-llegar)
3. [A quién queremos ayudar](#3-a-quién-queremos-ayudar)
4. [La propuesta: avisos locales por BLE](#4-la-propuesta-avisos-locales-por-ble)
5. [Cómo lo recibe el viajero](#5-cómo-lo-recibe-el-viajero)
6. [La demo funcional M3](#6-la-demo-funcional-m3)
7. [Valor para viajeros y Renfe](#7-valor-para-viajeros-y-renfe)
8. [Datos, validación y piloto](#8-datos-validación-y-piloto)

---

## 1. TrenLink: confianza incluso sin cobertura

**Objetivo:** presentar el proyecto y su promesa en una frase.

- Equipo 1 · Reto 01: informar mejor; Reto 03: incluir a más personas.
- Foco inicial: Alta Velocidad y Media/Larga Distancia.
- Mensaje de portada: **«Confianza en cada kilómetro, incluso sin cobertura».**

**Visual sugerido:** un tren AVE S-103, un móvil con un aviso de incidencia y una baliza a bordo.

## 2. El problema: el aviso puede no llegar

**Objetivo:** explicar por qué la información oportuna importa, especialmente ante una incidencia.

- En túneles, tramos rurales o momentos de saturación, la conexión móvil puede fallar y las apps dejar de actualizarse.
- Sin información clara y a tiempo, aumenta la incertidumbre y se debilita la confianza del viajero.
- Auriculares, ruido, dificultades auditivas o el idioma pueden dificultar la comprensión de la megafonía.

**Visual sugerido:** un trayecto con zonas sin cobertura y un aviso de incidencia que no llega al móvil.

## 3. A quién queremos ayudar

**Objetivo:** mostrar un foco concreto y el alcance que podría tener después.

- **Fase 1:** viajeros a bordo de Alta Velocidad y Media/Larga Distancia.
- Personas con auriculares, personas con dificultades auditivas y visitantes que necesitan recibir el aviso en su idioma.
- **Fase 2:** valorar la extensión a Cercanías y estaciones.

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
- El esquema visual propone un despliegue en un AVE S-103 y una baliza por coche. El alcance dibujado es orientativo.

**Recurso:** [esquema BLE editable del AVE S-103](trenlink-ble.html).  
**Visual sugerido:** tren → baliza BLE → móvil con la pantalla En Ruta.

## 6. La demo funcional M3

**Objetivo:** demostrar que el camino local por BLE es posible.

- El portátil prepara y revisa la transcripción del aviso y genera versiones en seis idiomas.
- Una Raspberry Pi Pico 2 W emite el mensaje por BLE.
- La app demo Android lo recibe y muestra una notificación, incluso con los datos móviles y el Wi-Fi desactivados.
- El Wi-Fi local queda como vía alternativa de demostración.

**Visual sugerido:** hacer una prueba en directo: emitir un aviso, apagar la conexión móvil y enseñar cómo aparece en Android.

## 7. Valor para viajeros y Renfe

**Objetivo:** resumir el beneficio y cómo comprobar si la propuesta funciona.

- Más tranquilidad cuando ocurre una incidencia y no hay conexión.
- Una alternativa visual y multilingüe para personas que pueden perderse el anuncio.
- Apoyo a interventores y otros canales; no sustituye al personal ni a la megafonía.
- Posibilidad de unificar y registrar avisos para análisis, si se integra con las fuentes operativas.

**Indicadores posibles:** continuidad de la información sin cobertura, tiempo hasta recibir el aviso, comprensión por idioma y confianza declarada por los viajeros.

## 8. Datos, validación y piloto

**Objetivo:** cerrar con lo que falta comprobar y la ayuda que se necesita.

- **Fuentes para estudiar:** Renfe Open Data (GTFS/GTFS-RT), datos de Adif sobre limitaciones de velocidad y listados de intervención/Sertren.
- **Pendiente:** validar acceso, formato y actualización de las fuentes e integración con En Ruta y PlayRenfe.
- Probar alcance BLE por coche, recepción en segundo plano, permisos y fiabilidad de los mensajes y traducciones.
- Empezar con un piloto acotado en Alta Velocidad/Media-Larga Distancia y valorar después Cercanías y estaciones.

**Ayuda que pedir a mentores:** contactos y validación de fuentes operativas, condiciones técnicas a bordo y diseño de un piloto medible.

---

**Cierre sugerido:** *«TrenLink no sustituye los canales que ya existen: añade una vía local para que el aviso también llegue cuando la conexión no acompaña».*

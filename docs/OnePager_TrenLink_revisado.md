# TrenLink — One-Pager Consolidado (Equipo 1)

> **Confianza en cada kilómetro, incluso sin cobertura.**  
> *Canal local mediante balizas Bluetooth Low Energy (BLE) económicas y de rápido despliegue a bordo, que lleva avisos en tiempo real, subtítulos y traducciones a la Nueva App de Renfe — incluso sin red móvil.*

---

## 01 · Reto elegido

- **Reto principal:** **Reto 01 — ¿Cómo informar mejor?** (*Información al viajero en tiempo real*).
- **Reto transversal:** **Reto 03 — ¿Cómo incluir a más personas?** (*Accesibilidad e inclusión digital*).
- **Foco inicial (Fase 1):** Experiencia a bordo en **Alta Velocidad, Larga y Media Distancia**, especialmente durante incidencias y zonas sin señal.

---

## 02 · Problema

En túneles, tramos rurales o momentos de red saturada, las apps dejan de actualizarse justo cuando ocurre una incidencia y **la falta de información clara y a tiempo rompe la confianza en Renfe**. Además, aunque suene la megafonía, **viajeros con auriculares** *(caso de uso masivo)*, ruido ambiente, **dificultades auditivas** o **barrera del idioma** impiden que el mensaje llegue de forma efectiva.

---

## 03 · Usuario objetivo (foco + impacto multi-segmento)

- **Fase 1 (foco acotado):** Viajeros a bordo de **Alta Velocidad y Media/Larga Distancia** (etapas *Viajar* y *Resolver*, sobre trenes 100 % gestionados por Renfe).
- **Alcance transversal con una sola solución:**
  - **Viajeros con auriculares *(impacto masivo)*:** reciben avisos y transcripciones en pantalla de bloqueo sin perderse paradas ni incidencias.
  - **Visitantes extranjeros:** consultan la megafonía y alertas traducidas a su idioma (**6 idiomas** en la demo).
  - **Accesibilidad universal:** personas con discapacidad auditiva o visual reciben subtítulos claros, vibración y compatibilidad con lectores de pantalla.
- **Fase 2 (extensión futura):** Aplicable con la misma arquitectura a **Cercanías y sus más de 800 estaciones** (confirmación de tren en andén, cambios de vía y guiado accesible).

---

## 04 · Idea de solución · Diferencial BLE

**TrenLink** instala **balizas BLE a bordo** para emitir avisos operativos y megafonía subtitulada/traducida localmente hacia la **Nueva App de Renfe** (potenciando su vista *En Ruta*), incluso sin Internet, datos móviles ni Wi-Fi.

- **Tecnología muy económica y muy rápida:** Balizas BLE de bajo coste (pocos euros por nodo), consumo mínimo y despliegue en **semanas** sin obras invasivas ni intervención en sistemas críticos de seguridad. Compatible con la flota heterogénea de Renfe (trenes nuevos y actuales).
- **Adopción de la Nueva App de Renfe al embarcar:** Si el viajero ya tiene la app, el beacon BLE activa las alertas automáticamente al subir; si aún no la tiene instalada, el entorno de embarque *(proximidad BLE apoyada por QR/NFC con App Clip / Instant App y aviso en el portal PlayRenfe)* le invita en un toque a **descargarse la app de Renfe** para recibir avisos en tiempo real.
- **Rigor técnico y coherencia:** La baliza no envía una *push* de servidor: la app cercana recibe el *broadcast* BLE local y genera la notificación en el móvil (requiere Bluetooth activo, app y permisos). **Complementa —no sustituye—** la megafonía, las pantallas ni la labor del personal ferroviario, garantizando mensajes claros, coherentes y consistentes.

**Flujo diferencial:** `Aviso del tren (Sertren / megafonía)` → `Broadcast BLE local (barato y rápido)` → `App Renfe (notificación en 6 idiomas, sin cobertura)`

---

## 05 · Datos

- **Fuentes abiertas:** **Renfe Open Data** (`CC-BY-4.0`: GTFS y GTFS-RT de AV/LD/MD) y **Limitaciones Temporales de Velocidad (LTV) de Adif** para contextualizar reducciones de velocidad y tiempos de llegada.
- **Fuentes operativas a validar con Renfe:** Integración, formato y actualización de avisos internos, incluidos los **listados de intervención / Sertren** (herramienta que ya opera sin cobertura a bordo).
- **Transparencia en la demo:** La demo utiliza rutas de ejemplo y avisos generados localmente, claramente etiquetados como simulados.

---

## 06 · Modalidad · M3 (Demo funcional)

Demostración funcional acotada en **Android** con hardware real:
- Un portátil procesa/revisa la transcripción del aviso de megafonía y lo traduce a **seis idiomas**.
- Un pequeño emisor Bluetooth de bajo coste (**Raspberry Pi Pico 2 W**) transmite el aviso por **broadcast BLE** al móvil Android **sin cobertura (datos móviles y Wi-Fi desactivados)**, que muestra la notificación en el idioma elegido.
- Wi-Fi local disponible como vía complementaria de prueba.

---

## 07 · Ayuda que necesitaremos

- Validar fuentes operativas e integración con **listados de intervención / Sertren** y encaje con la **Nueva App de Renfe (*En Ruta*) y PlayRenfe**.
- Contrastar alcance BLE por coche en material de Alta Velocidad / Media Distancia (ej. **serie S-103**), recepción con la app en segundo plano y comprensión de mensajes con viajeros y personal ferroviario.

---

## Valor para Renfe y medición de impacto (KPIs)

Refuerza la **confianza** del viajero en el momento más crítico (incidencias sin señal), llega a múltiples segmentos con una inversión mínima, apoya al personal a bordo e impulsa descargas de la **Nueva App de Renfe**.

| Indicador (KPI) | Qué mide |
|---|---|
| **Continuidad informativa** | % del trayecto con información activa en zonas sin cobertura móvil |
| **Alcance inclusivo** | % de viajeros (auriculares, extranjeros, accesibilidad) que leen avisos críticos en <30 s |
| **Adopción digital** | Tasa de descargas y activaciones de la Nueva App de Renfe generadas al embarcar |
| **Confianza y operación** | Mejora del NPS de información a bordo y reducción de consultas repetitivas a la tripulación |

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
  - **Visitantes extranjeros:** consultan la megafonía y alertas traducidas al idioma del usuario.
  - **Accesibilidad universal:** personas con discapacidad auditiva o visual reciben subtítulos claros, vibración y compatibilidad con lectores de pantalla.
- **Fase 2 (extensión futura):** Aplicable con la misma arquitectura a **Cercanías y sus más de 800 estaciones** (confirmación de tren en andén, cambios de vía y guiado accesible).

---

## 04 · Solución propuesta

**TrenLink** utiliza **balizas BLE a bordo** para emitir avisos de megafonía e incidencias hacia la **Nueva App de Renfe**, en su experiencia *En Ruta*. La app recibe el *broadcast* Bluetooth y crea una notificación local, incluso sin Internet, datos móviles o Wi-Fi. Requiere Bluetooth activo, la app y los permisos correspondientes; **complementa —no sustituye—** la megafonía, las pantallas ni al personal ferroviario.

**Flujo del aviso:** `Aviso del tren` → `Broadcast BLE local` → `Notificación en En Ruta`

### Valor para Renfe

- **Avisos incluso sin red:** mantiene una vía de comunicación en zonas de poca cobertura o cuando la red está saturada.
- **Mejoras en accesibilidad:** ofrece avisos visibles a personas con dificultades auditivas y mensajes en el idioma del usuario.
- **Adopción de la app:** *En Ruta* aporta información útil del viaje como valor añadido en el móvil.
- **Confianza y soporte:** facilita la difusión inmediata de las comunicaciones y apoya al personal a bordo.

**Mockup conceptual de notificación:**

> **Incidencia · Aviso local**  
> Información de tu tren  
> Tu tren circula con retraso. Recibirás aquí las próximas actualizaciones.  
> *Recibido por BLE · sin conexión*

---

## 05 · Datos

- **Diccionario de incidencias de Renfe** para los avisos.
- **Renfe Open Data** para la simulación de la ruta en la demo.

---

## 06 · Modalidad · M3 (Demo funcional)

Demostración funcional acotada en **Android e iOS** con hardware real:
- Un portátil procesa/revisa la transcripción del aviso de megafonía y lo traduce al idioma del usuario.
- Un pequeño emisor Bluetooth de bajo coste (**Raspberry Pi Pico 2 W**) transmite el aviso por **broadcast BLE** al móvil, que muestra la notificación en el idioma del usuario.

### Capturas de la demo real (pantalla de bloqueo)

| Android · Gallego (Notificación en directo + alerta) | iOS · Francés (Live Activity + aviso en bloqueo) |
|---|---|
| ![Captura en Android con notificación local y notificación en directo en gallego](img/captura-android-notificaciones.jpg) | ![Captura en iOS con Live Activity y notificación en pantalla de bloqueo en francés](img/captura-ios-live-activity.jpg) |

---

## 07 · Ayuda que necesitaremos

- Validar fuentes operativas e integración con **listados de intervención / Sertren** y encaje con la **Nueva App de Renfe (*En Ruta*) y PlayRenfe**.
- Información sobre los segmentos de usuarios: con auriculares, extranjeros, personas con capacidad auditiva reducida, etc.

---

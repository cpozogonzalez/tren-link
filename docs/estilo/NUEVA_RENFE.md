# Nueva Renfe

Referencia de recursos del APK Android **1.4.0-rc-polaris-pro-202611241795511067**. Los patrones de En ruta corresponden al prototipo del proyecto. Esta guía describe esa versión de referencia y propone pautas para mockups.

## Identidad y paleta

| Uso | Valor | Procedencia |
| --- | --- | --- |
| Morado de marca | `#5B064B` | Vector del logotipo del APK. La demo lo usa en la acción principal y el recorrido. |
| Azul | `#064E91` | Recurso `colorAccent` del APK. Su uso depende de la pantalla. |
| Fondo claro / tarjeta | `#F6F6F8` / `#FFFFFF` | Paleta de En ruta. |
| Morado suave | `#F3E8F0` | Fondo de selección o aviso informativo en En ruta. |
| Texto principal / secundario | `#0F0F0F` / `#676C73` | Paleta de En ruta. |
| Separador | `#D8DDE4` | Paleta de En ruta. |

**Renfe Sans** tiene archivos Regular, Medium y Bold en el APK. Para mockups, usa 24–28 para el título, 16 para el cuerpo y 13–14 para etiquetas. Reserva Bold para el título y el dato que responde a la pregunta principal de la pantalla. Usa múltiplos de 4 para espaciado, margen lateral de 16 y radios de 12–16 como base de maqueta.

## Patrones para dibujar pantallas

- **Viajes y billete.** Encabezado breve. Da prioridad a origen, destino, fecha y hora. Agrupa tren, coche y asiento. Coloca el acceso al billete cerca de esos datos. Usa un QR ficticio con la indicación «Demo».
- **En ruta.** Orden sugerido para el prototipo: destino y llegada, mapa, próxima parada, acceso a «Tu tren». Pinta el tramo activo en morado y deja las paradas pasadas en gris. Muestra «Retraso» junto a los minutos cuando cambie la estimación.
- **Tu tren.** Usa una fila horizontal de coches para elegir uno y un plano vertical para el detalle. Distingue el asiento asignado y rotula la disponibilidad de aseos junto al icono.
- **Movimiento.** El APK contiene `home_background.gif` y `progress_circle.json`. Para nuevas maquetas, conserva la posición del encabezado al actualizar la hora y anima únicamente el recorrido o la entrada de un aviso. Usa 200–320 ms como punto de partida de prototipo.

**Brief reutilizable** — Pantalla móvil de En ruta para un AVE Madrid–Sevilla. Fondo gris claro, tarjetas blancas, Renfe Sans y acento morado. Destaca la llegada estimada y la próxima parada en una tarjeta con mapa. Un botón «Tu tren» abre la vista de coches. Rotula como demo los datos simulados.

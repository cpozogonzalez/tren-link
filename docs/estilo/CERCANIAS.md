# Cercanías

Referencia visual del APK Android **4.9.2** y de la demo **MZA Cercanías** de este repositorio. La demo conserva la distinción visual entre el planificador, el andén y «En camino».

## Identidad y paleta

| Uso | Valor | Procedencia |
| --- | --- | --- |
| Rojo de marca | `#DC1B1F` | Recurso `renfe_cercanias_rojo_500` del APK. |
| Texto principal / superficie | `#0D0D0D` / `#FFFFFF` | Recursos del APK. |
| Fondo secundario | `#F0F1F6` | Demo MZA. |
| Vía / dato informativo | `#1259AD` sobre `#E6F1FF` | Demo MZA. |
| Confirmación y TrenLink | `#007852` sobre `#E3F7EF` | Demo MZA. |
| Insignias de línea | [Color por línea](../../android/cercanias/src/main/assets/routes.json) | Datos de los recorridos de la demo. Acompaña siempre el color con el número de línea. |

**Cercanías Sans** está disponible en el APK en Regular, Medium y Bold. La demo usa texto de 15–16, títulos de 17–23, radio de 18 y botones de acción en rojo con forma de píldora. Conserva margen lateral de 16 en las tarjetas del planificador.

## Patrones para dibujar pantallas

- **Planificador.** Encabezado claro, bloque «De / A» con inversión de sentido y tarjetas de itinerario. Prioriza línea, destino, vía y duración.
- **Andén.** Muestra primero la confirmación del tren, el cambio de vía o el aviso de espera. Con la detección correcta, destaca el coche menos ocupado y explica la dirección desde la posición del viajero. Las barras llevan porcentajes y el coche recomendado va rotulado.
- **En camino.** Cabecera roja, resumen de llegada en gris claro, mapa con el color de la línea y panel negro para la próxima parada. Debajo van ocupación, servicios y megafonía. Identifica los datos locales con las ondas de TrenLink.
- **Movimiento.** Los tutoriales `tutorial_schedules_block4.png`, `tutorial_schedules_block5.png` y `tutorial_seguimiento.json` del APK son la referencia. La demo usa una entrada de información de 333 ms basada en diez fotogramas del tutorial y un desplazamiento lateral de 320 ms entre pantallas.

**Brief reutilizable** — Pantalla «En el andén» para un C-3 en Chamartín. Fondo blanco, Cercanías Sans, insignia morada C-3, aviso verde «Este es tu tren» y chip azul «Vía 3». Muestra seis coches con el menos ocupado resaltado y un bloque de megafonía con selector de idioma. Usa la marca MZA en el prototipo interno.

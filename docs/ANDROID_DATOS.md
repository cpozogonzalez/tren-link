# Tramo Chamartín–Atocha

La demostración contiene 21 ejemplos, 11 hacia Atocha y 10 hacia Chamartín. Cada uno representa una combinación de línea, sentido y secuencia de paradas en el tramo. El destino del tren puede quedar más allá de la estación donde termina la simulación. Se ha elegido un destino representativo por patrón, sin enumerar todas las cabeceras ni todas las salidas.

| Paso por | Líneas en el tramo | Particularidades |
| --- | --- | --- |
| Sol | C-3, C-4, C-4a, C-4b | El viaje `1046D27480C4b` hacia Parla omite Nuevos Ministerios en el fichero. Se incluye además del patrón habitual. |
| Recoletos | C-1, C-2, C-7, C-10 | La C-1 tiene muy pocos viajes que cubran el tramo completo. Los ejemplos salen a las 00:26 de Chamartín y a las 05:16 de Atocha en el horario de referencia. |
| Recoletos, con continuidad en Chamartín | C-8a, C-8b | La etiqueta muestra el ramal asociado. El GTFS codifica el tramo central como C-2 en los cuatro casos. |

Para identificar la continuidad se han enlazado dos viajes del mismo vehículo según el campo `block_id`, con parada común en Chamartín y hasta cinco minutos entre llegada y salida. Es una interpretación para la demo. El fichero por sí solo no confirma la rotulación en el andén ni si se permite permanecer a bordo.

| Ramal | Hacia Atocha, bloque y destino | Hacia Chamartín, bloque y destino |
| --- | --- | --- |
| C-8a | `1046D36002` · Guadalajara | `1046D75517` · El Escorial |
| C-8b | `1046D17124` · Guadalajara | `1046D75603` · Cercedilla |

## Procedencia y adaptación

Fuente de datos de horarios y colores de línea [Open Data Renfe, Horarios cercanías](https://data.renfe.com/es/dataset/horarios-cercanias), bajo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [GTFS descargado](https://ssl.renfe.com/ftransit/Fichero_CER_FOMENTO/fomento_transit.zip) el 13 de diciembre de 2026, SHA-256 `3b1fdf2ebbcc0dfed6e2bd6471b0122d5774df703362edf3e1264ddd1cb46883`. Pueden consultarse también las fichas de [Sol](https://www.renfe.com/es/es/cercanias/cercanias-madrid/rodajes/estacion-sol) y [Recoletos](https://www.renfe.com/es/es/inspirate/estaciones/estacion-recoletos).

Se ordenaron las paradas por `stop_sequence` de cada viaje del núcleo de Madrid y se recortó cada secuencia entre las estaciones 17000 y 18000. Los 17 patrones directos y los cuatro ejemplos de continuidad de [`routes.json`](../android/cercanias/src/main/assets/routes.json) usan viajes del servicio `1046D`. Se abreviaron los nombres, se tomaron cinco dígitos del identificador del viaje central como distintivo de demostración y se expresaron las llegadas en minutos desde la salida. Los 21 ejemplos duran 13 minutos en el horario. La app simula el reloj, las vías, los avisos y el estado del tren. No sirve para planificar viajes.

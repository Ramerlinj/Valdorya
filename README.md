# El Expreso de la Aurora

**Valdorya** es una aventura cooperativa en primera persona sobre una tripulación que recorre
una cordillera mágica en un antiguo tren de vapor. El juego está en fase de prototipo y se está
construyendo con **Godot 4.8**.

## Prototipo actual

El blockout jugable incluye:

- Un tren recorrible entre **Puerto Bruma** (0 m) y **Pinoazul** (1,5 km), con continuación hasta
  2 km, cabina transitable, palancas físicas de marcha y freno de emergencia, tablero de consola en
  km/h, guía de próxima parada y frenado, señales por bloques, tren de carga con apartadero,
  colisión con daño, descarrilamiento y restauración desde checkpoint.
- Un andén de blockout en Pinoazul, puertas deslizantes en ambos lados del vagón con controles
  `IZQ`/`DER` desde cabina y paneles interiores/exteriores, pasajeros que suben y bajan, y
  diálogos breves con opciones disponibles para cualquier rol.
- La primera entrega del Hito 4: Lía, aprendiz de correo, viaja a bordo con su bolsa y baja en
  Pinoazul; Inés, la campanera, recibe la carta de Mara, la campana vuelve a sonar y se enciende el
  primer farol.
- El primer incremento del Hito 5: misión «La carta que esperaba la vía» con estados de aceptar,
  completar y cobrar, recompensa de 120 monedas y fondo compartido visible en el HUD.
- Raíles, traviesas, balasto y franjas laterales transitables provisionales, con el tren elevado
  sobre la vía y salto con `Espacio` para volver a bordo.
- Menú de pausa con opción de balanceo de cámara. Las cifras, el audio y el arte son provisionales.

### Ejecutar

Abre `valdorya/project.godot` en Godot 4.8 y ejecuta el proyecto con **F6** o desde la escena
principal configurada.

También puedes iniciarlo desde la raíz del repositorio:

```bash
godot --path valdorya
```

### Controles del prototipo

- **WASD:** moverse.
- **Espacio:** saltar.
- **Ratón:** mirar.
- **E:** interactuar (palancas de cabina, controles de puertas, habar con pasajeros y botones).
- **Clic izquierdo + arrastrar arriba/abajo sobre la palanca de marcha:** regular la velocidad objetivo.
- **R:** subir un escalón de velocidad desde cabina (alternativa a la palanca).
- **F / clic en la palanca de freno:** poner o quitar el freno de emergencia (alternativa a `E`).
- **1–9 / clic:** elegir opciones de diálogo; **Esc** cierra el diálogo o abre la pausa según el caso.
- **Escape:** pausa; liberar/capturar el ratón según el estado.

### Pruebas

Las pruebas headless del prototipo están versionadas en `valdorya/tests/`:

```bash
for test in valdorya/tests/test_*.gd; do
  timeout 180 godot --headless --fixed-fps 60 --path valdorya --script "res://tests/$(basename "$test")"
done
```

## Documentación

- [Biblia narrativa](HISTORIA_BASE.md)
- [Plan de desarrollo](valdorya/PLAN_DESARROLLO.md)

El plan y los nombres propios son provisionales y se irán afinando durante el desarrollo.

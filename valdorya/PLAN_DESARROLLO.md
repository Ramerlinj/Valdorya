# Plan de desarrollo — El Expreso de la Aurora

- **Proyecto:** Valdorya
- **Versión del plan:** 0.2
- **Motor:** Godot 4
- **Modelado 3D:** Blender
- **Documento narrativo:** [`../HISTORIA_BASE.md`](../HISTORIA_BASE.md)
- **Skills disponibles:** [`../.opencode/skills/`](../.opencode/skills/)

Este plan convierte la historia acordada en hitos verificables. Primero se construirá una
rebanada pequeña que se pueda jugar; después se ampliará con mantenimiento, peligros, economía
y contenido. Las cifras de velocidad, precios y tiempos se decidirán probando el juego, no a
ojo.

## 1. Estado actual

- [x] Existe el proyecto Godot en `valdorya/`.
- [x] El archivo `project.godot` identifica el proyecto como **Valdorya**.
- [x] La configuración del proyecto declara Godot **4.8**, renderer **Forward Plus** y
  **Jolt Physics**.
- [x] La historia base está en `../HISTORIA_BASE.md`.
- [x] Las seis skills de diseño de juego están instaladas en `../.opencode/skills/`.
- [x] Godot y Blender están descargados y abiertos/en ejecución, según confirma el usuario.
- [x] Godot y Blender se pueden invocar desde la terminal: Godot 4.8 y Blender 5.3.1.
- [x] Se creó `scenes/prototype_wagon/prototype_wagon.tscn` como escena principal del prototipo.
- [x] Se añadieron jugador FPS, acciones reasignables de `InputMap`, raycast de interacción y
  palanca de prueba.
- [x] Movimiento, colisión con el suelo, raycast, interacción, feedback y antirrepetición pasan
  una prueba automatizada.
- [x] Scripts y escenas pasan los validadores de Godot; el arranque headless no muestra errores.
- [x] Se inicializó Git en la raíz del espacio de trabajo; `.opencode/` y la caché `.godot/` se
  excluyen del repositorio.
- [x] El usuario eligió crear `Ramerlinj/Valdorya` público y autorizó habilitar temporalmente la
  escritura de GitHub.
- [x] El primer commit validado ya está publicado en la rama `main`; el MCP de escritura volvió a
  quedar deshabilitado después del envío.
- [x] Remoto público: [`github.com/Ramerlinj/Valdorya`](https://github.com/Ramerlinj/Valdorya).
  Commit inicial: `d59878b`.
- [ ] Confirmar la conexión con Blender MCP y probar una exportación sencilla a `.glb`.
- [ ] Revisar sensibilidad del ratón y comodidad en una prueba manual con ventana.

> **Nota de alcance:** la prioridad actual es completar el prototipo para un jugador. La integración
> multijugador se pospone para más adelante; el trabajo ENet experimental se conserva fuera de
> `main`. El blockout del vagón no tiene modelos finales. El proyecto usa Godot 4.8, Forward Plus y
> Jolt.

## 2. Equipo de desarrollo y revisión

- **Implementación y coordinación — agente principal:** descompone hitos, modifica el proyecto,
  ejecuta las validaciones y mantiene este plan al día.
- **Ingeniero revisor exigente — agente auditor:** trabaja en modo de solo lectura y revisa cada
  cambio relevante; reporta bloqueantes, riesgos y mejoras con archivo, motivo y corrección
  verificable. No modifica archivos por su cuenta.
- **Prueba visual y funcional:** cada cambio de escena se valida en Godot y, cuando sea posible,
  con captura de pantalla. No se considera terminado solo porque el parser lo acepte.
- **Publicación incremental:** cada hito cerrado se prepara en un commit separado y se sube a
  `Ramerlinj/Valdorya` después de pasar revisión y pruebas; la escritura se desactiva al terminar
  cada publicación.

## 3. Visión y alcance

### Juego acordado

- Aventura cooperativa mágica en 3D para **1–4 jugadores en línea**.
- Cámara en **primera persona**; se puede caminar por el tren mientras avanza.
- Tren alpino antiguo de vapor y carbón, con estilo de cuento estilizado.
- Cooperación flexible entre Maquinista, Fogonero/Mecánico, Señalero/Cartógrafo y Afinador de
  ruta.
- Pasajeros con conversaciones breves, elecciones y encargos opcionales.
- Riesgos ferroviarios legibles: semáforos, trenes de tráfico, límites de curva, averías y
  desprendimientos.
- Sin combate como mecánica central.

### Objetivo del primer vertical slice

Completar un viaje corto de **Puerto Bruma a Pinoazul**:

1. Preparar El Lucero y recibir a Lía con el correo.
2. Salir y aprender a regular velocidad y freno.
3. Respetar un semáforo y ceder el paso a un tren de carga.
4. Recorrer los vagones en primera persona y observar el paisaje.
5. Detenerse en Pinoazul, asegurar el tren y operar el control de puertas.
6. Entregar la carta de Mara a la campanera, reactivar el farol y cobrar una recompensa
   compartida.
7. Comprar una mejora sencilla en la tienda de la estación.

El tutorial enseña señales y frenado sin provocar un choque. Los descarrilamientos y
desprendimientos se incorporarán después, cuando los controles ya se entiendan.

### Fuera del primer prototipo

- Campaña completa y todas las estaciones de Valdoria.
- Combate.
- Simulación detallada de una caldera real.
- Servidores públicos, emparejamiento global o economía persistente.
- Necesidades constantes de pasajeros como hambre o comodidad.
- Arte final de todos los vagones, personajes y paisajes.

## 4. Reglas de trabajo

- [ ] Mantener `../HISTORIA_BASE.md` como referencia narrativa.
- [ ] Probar movimiento, escala e interacción con bloques simples antes de producir arte final.
- [ ] Completar primero el bucle principal en modo individual; diseñar los sistemas de forma que
  puedan sincronizarse cuando se retome el multijugador, sin introducir ahora una dependencia de red.
- [ ] Al retomar el multijugador, mantener la simulación del tren bajo una autoridad clara para que
  todos vean la misma velocidad, señales, puertas y averías.
- [ ] Evitar que una avería, falta de dinero o tarea de rol bloquee la campaña.
- [ ] Enseñar cada peligro con aviso antes de usarlo como prueba.
- [ ] Revisar visualmente los modelos en Blender y dentro de Godot; no dar un asset por terminado
  solo porque exportó.
- [ ] Registrar fuente y licencia de cualquier asset externo.
- [ ] No instalar plugins, paquetes o servicios de pago sin confirmar que hacen falta.

## 5. Hitos y tareas

### Hito 0 — Comprobar el entorno y proteger el proyecto

- [x] Identificar la versión exacta de Godot que abre `valdorya/project.godot`.
- [x] Localizar Godot y Blender y comprobar que responden desde la terminal.
- [x] Confirmar que el proyecto importa y abre sin errores.
- [ ] Confirmar Blender MCP en una sesión de Blender abierta.
- [ ] Probar una malla sencilla: crearla, verla desde varios ángulos y exportarla como `.glb`.
- [ ] Confirmar que Godot importa ese `.glb` correctamente.
- [x] Revisar exclusiones de Git e inicializar el repositorio local en la raíz del espacio de
  trabajo.
- [x] Crear y publicar el primer commit del prototipo como respaldo inicial.

**Criterio de salida:** Godot abre el proyecto existente; Blender puede exportar un modelo de
prueba que Godot importa; se conoce cómo ejecutar ambos para validar cambios.

### Hito 1 — Esqueleto jugable y primera persona

- [x] Crear una escena principal de prueba y una escena reutilizable de jugador.
- [x] Implementar movimiento en primera persona, cámara, colisiones y controles de `InputMap`.
- [x] Añadir interacción contextual con rayo, indicación en HUD y feedback de la palanca.
- [x] Mostrar manos/herramientas solo durante las interacciones.
- [x] Añadir en Configuración un interruptor de balanceo, activado por defecto.
- [x] Construir un vagón gris de blockout, con medidas iniciales más cercanas a un coche de
  pasajeros.
- [x] Hacer que el jugador camine por el vagón mientras este se mueve.
- [x] Aplicar balanceo perceptible del tren, cuidando que no interfiera con apuntar o interactuar.
- [x] Ajustar el balanceo según la velocidad: se concentra en el tramo lento y se anula al ir rápido.
- [x] Validar visualmente las ventanas y referencias exteriores del blockout para percibir el avance.
- [x] Añadir una palanca interactiva de prueba y verificar el alcance del raycast.

**Criterio de salida:** se puede recorrer un vagón en primera persona, interactuar con una
palanca y distinguir el movimiento del tren sin mareo excesivo.

**Estado del blockout:** el vagón se desplaza sobre una plataforma física sincronizada; el
personaje puede caminar respecto a ella. Esc abre un menú que pausa el juego, con Reanudar,
Configuración y Salir; Configuración ofrece un interruptor de balanceo activado por defecto. El
balanceo se nota más a baja velocidad y se anula a velocidad alta o cuando se desactiva; el usuario
aceptó provisionalmente su comodidad. Una mano/herramienta de blockout aparece con un movimiento
breve solo al interactuar. La prueba automatizada cubre transporte, locomoción relativa, menú,
ajuste, aparición/desaparición de la herramienta e interacción. Se añadieron aberturas laterales y
postes luminosos estáticos como primera referencia exterior; dos capturas confirman que los postes
pasan por las ventanas mientras avanza el vagón.

### Hito 2 — Prueba temprana de multijugador (pospuesto)

**Estado:** pospuesto por decisión del usuario hasta que el prototipo individual tenga un recorrido
jugable. El prototipo ENet experimental se conserva en la rama local `wip/multiplayer-hito2` y no
forma parte de `main`; no se considera un hito terminado ni publicado.

- [ ] Crear una partida de prueba con un anfitrión y un cliente.
- [ ] Replicar posición y orientación de los jugadores.
- [ ] Replicar una interacción compartida, empezando por la palanca de prueba.
- [ ] Definir qué instancia tiene autoridad sobre el estado del tren y sus sistemas.
- [ ] Replicar posición/velocidad del tren y cambios de estado de puertas y controles.
- [ ] Probar desconexión y reconexión básica sin corromper la sesión.
- [ ] Verificar que la base funcione con 1–4 jugadores, aunque el primer test use dos.
- [ ] Documentar diferencias entre prueba local/LAN y futura conexión por Internet.

**Criterio de salida:** dos jugadores pueden entrar a la misma prueba, verse, caminar y accionar
un control cuyo resultado se sincroniza.

**Dependencia externa futura:** Godot puede servir para las primeras pruebas de red. Para
sesiones públicas por Internet podría hacer falta resolver lobby, relay o alojamiento. No se
elegirá ni instalará un servicio externo hasta probar el prototipo y acordar la necesidad.

### Hito 3 — Tren, cabina y operación ferroviaria (prioridad individual)

- [x] Construir el blockout de locomotora, cabina y un vagón de pasajeros.
- [x] Definir un recorrido recto de prueba entre Puerto Bruma y Pinoazul, con continuación de
  blockout y fin de tramo después de la estación.
- [x] Implementar avance híbrido de prueba: el tren sigue los puntos y la tripulación controla
  velocidad y freno.
- [x] Añadir frenado automático de aproximación y parada a velocidad cero en Pinoazul.
- [x] Añadir indicador de velocidad en el HUD y controles contextuales de aceleración/freno de
  servicio desde la cabina.
- [x] Añadir palancas físicas de marcha y freno en la cabina.
- [x] Añadir raíles visibles y un suelo lateral transitable provisional a lo largo de la vía.
- [x] Añadir un tablero funcional mínimo de instrumentación en la consola.
- [x] Dividir la vía en tramos para saber si están libres u ocupados.
- [x] Añadir semáforos verde/amarillo/rojo con iconos y avisos sonoros de alto/precaución.
- [x] Crear un tren de carga controlado por el juego para enseñar el derecho de paso.
- [x] Hacer que ignorar un rojo pueda causar una colisión, detener el tren y dañar un componente
  reparable.
- [ ] Integrar letreros de velocidad máxima antes de curvas jugables (hay un letrero provisional
  en la recta de prueba).
- [x] Añadir avisos graduales de exceso de velocidad en el tablero y en el movimiento del tren.
- [x] Implementar descarrilamiento solo al superar claramente el margen peligroso,
  manteniendo el exceso sostenido dentro de la zona de prueba.
- [x] Al descarrilar, reiniciar automáticamente desde la última estación y conservar el daño.
- [x] Ajustar velocidades y márgenes mediante pruebas; no fijar cifras finales en el diseño
  antes de medirlas.

**Progreso:** el vagón de pasajeros ya conecta con una cabina de conducción transitable en el
blockout de locomotora. Incluye una abertura con colisión en el tabique, piso y paredes de cabina,
parabrisas, consola y una silueta exterior sencilla con ruedas. Se validó la escena y una prueba de
movimiento confirma que el jugador cruza en ambos sentidos mientras el tren avanza, permanece sobre
el piso y que el cuerpo de colisión auxiliar termina alineado tras la prueba. Las palancas físicas de cabina permiten regular la marcha (arrastre continuo o pasos de 0,6 m/s,
hasta 6 m/s) y un freno de emergencia enclavado; R y F siguen como alternativas de teclado y el
HUD muestra la velocidad actual. Se comprobó el control
contextual, la aceleración/frenada, el límite de velocidad y la actualización del HUD. La consola
ahora incorpora una pantalla diegética que muestra velocidad actual y objetivo, estado de marcha y
ruta o estación; el HUD conserva la lectura alternativa. Se verificó la actualización del tablero al
acelerar, frenar y detenerse. Los controles de cabina combinan palancas físicas interactuables con atajos de teclado. El tren
sigue puntos de ruta en un tramo recto de prueba Puerto Bruma–Pinoazul; adapta la velocidad objetivo
para frenar antes de la estación y confirma la parada en HUD y consola. Pinoazul es ahora una parada
intermedia a 600 m: desde la cabina se puede reanudar el viaje por una continuación recta de blockout
de 200 m, hasta el fin de tramo de prueba a 800 m. Hay ocho bloques de señalización visibles de 100 m
hasta ese extremo y un bloque oculto y silencioso de despeje (800–824 m) para seguir registrando la
huella frontal aproximada del tren, sin presentar una vía transitable más allá del fin de prueba. La
longitud del corredor y la separación entre señales siguen siendo valores de blockout, no escala final.
El controlador conserva en memoria Puerto Bruma como checkpoint inicial y actualiza nombre, distancia
e índice de ruta al alcanzar otra estación. La restauración desde el último checkpoint (API pública
usada por la recuperación automática y las pruebas headless) devuelve tren, cabina, jugador, carguero,
bloques, señales y HUD a un estado coherente en Puerto Bruma o Pinoazul; conserva el daño. En Puerto
Bruma el carguero vuelve a iniciar su aproximación; en Pinoazul permanece estacionado en el apartadero
hasta que la cola del tren supera el margen de despeje. Tras viajar montado, la restauración espera un
tick de física para que el cuerpo sincronizado se asiente antes de recolocar al jugador y suprime el
arrastre de plataforma de ese paso; así el jugador termina en el punto seguro sin deslizarse,
comprobado con el descarrilamiento real de la escena. El descarrilamiento se activa tras 1,5 s por
encima de 1,8 veces el límite real dentro de la zona, aplica daño una sola vez, inmoviliza el tren y
solicita esa recuperación tras una pausa breve que se congela si el juego está en pausa. Durante ese
aviso la cabina indica que el tren está descarrilado y bloquea la marcha y el enclavamiento del
freno de emergencia (solo permite liberarlo si ya estaba aplicado). Sus umbrales y daño son
provisionales y pasan pruebas headless de zona, persistencia, activación única, pausa y restauración
automática.
La ocupación determina el aspecto de cada señal: rojo si su bloque está ocupado por otro tren o por
el propio tren una vez pasada la cabina, amarillo si el siguiente bloque está ocupado y verde si
ambos están libres; los avisos sonoros solo se disparan para señales por delante de la cabina. Los aspectos visibles usan formas
geométricas distinguibles; en la vía principal, los cambios a rojo/amarillo reproducen un aviso
espacial breve, con alcance configurado provisionalmente a 160 m para el espaciado de prueba. Los dos
WAV son mono a 22,05 kHz con pico medido de −15,4 dBFS y el reproductor 3D está a 0 dB con unidad de
80 m y distancia máxima de 160 m; como aún no hay otros sonidos de referencia, falta ajustar el nivel
percibido al escucharlo en partida. Se comprobaron mediante pruebas las transiciones de aspecto, la
ocupación/liberación y el disparo del audio, incluidos los cambios provocados por el carguero; las
señales visuales del apartadero no llevan reproductor de audio para no duplicar avisos. El tren de
carga de blockout muestra «CEDA EL PASO», ocupa los bloques de la vía principal durante la
aproximación y entra gradualmente a un apartadero paralelo con ocupación y señales propias; durante el
cambio, ambos tramos quedan protegidos. El tren del jugador puede esperarlo en rojo, reanudar el
recorrido, pasar al carguero detenido con separación lateral y liberar el apartadero solo cuando la
cola del tren haya despejado el margen. Con el carguero partiendo a 300 m, una medición headless de la
escena completa da llegada del jugador a la señal de 500 m (frenando a 2,4 m/s en la zona de 9 km/h) a
los 104,1 s, parada en 495,5 m y 18,4 s de espera en rojo mientras el carguero entra al apartadero a
los 125,0 s; la estación se alcanza a los 151,4 s y el carguero libera el apartadero a los 157,8 s. Si
se ignora el rojo, el contacto ocurre a los 118,3 s (front=572,9 m, desplazamiento lateral 3,2 m) con
65 puntos de daño. Mantener 6 m/s en la zona descarrila a los 59,9 s (front=369,0 m), conserva 55% de
integridad y recupera en Puerto Bruma. Una regresión headless recorre la espera, la entrada al
apartadero, la parada en Pinoazul y el adelantamiento sin daño ni ocupación falsa en la vía principal.
La distancia y velocidad del carguero, la geometría del apartadero (vías paralelas de blockout, sin
desvío dibujado en la transición) y sus márgenes siguen siendo valores de blockout; las cifras
anteriores son mediciones provisionales de calibración. La
señalización sigue siendo informativa: ignorar el rojo y alcanzar la huella del carguero provoca el
contacto aproximado, detiene el tren y daña el acople delantero. El HUD y la consola mantienen el daño
hasta repararlo; la interacción de reparación corresponde al Hito 6. No se usan cuerpos físicos de
colisión entre trenes: la protección sigue calculándose por distancia de ruta y está limitada a este
tramo recto.
También hay un único letrero de 9 km/h y un tramo recto
de aviso configurable. Como valores provisionales de prueba, el letrero está a 260 m, la zona cubre las
distancias de ruta 360–420 m, el preaviso aparece hasta 240 m antes de la zona y el margen adicional de
frenado es de 30 m. El HUD y la consola muestran la proximidad, avisan cuándo iniciar el frenado según
la velocidad y distinguen exceso moderado/alto; un balanceo leve acompaña los dos niveles de exceso y
respeta la opción de movimiento reducido. El aviso anticipado es informativo; la protección de
descarrilamiento solo actúa al superar sostenidamente el margen de peligro configurado. El límite y
los umbrales siguen siendo provisionales. Falta validar mediante una prueba manual las cifras y el
nivel percibido del audio de señales. La integración de letreros y límites en curvas reales y la curva
jugable se difieren al Hito 7, por decisión de alcance. La salida tras Pinoazul sigue siendo recta; el
apartadero actual es solo blockout de la zona de carga.
La cabina incorpora dos palancas físicas sobre la consola: `CabThrottleLever` (marcha, regulable
continuamente haciendo clic sobre ella y arrastrando el ratón arriba/abajo, o por saltos de 0,6 m/s
con `E`; `R` sigue como alternativa) y `CabBrakeLever` (freno de emergencia enclavado que se pone o
quita con `E`, clic o `F` indistintamente con el tren parado, arrancando o en marcha, y que no se
libera al accionar la marcha), ambas con indicador, rótulo de estado y manilla animada. El jugador
puede saltar con `Espacio` (altura suficiente para volver al piso del vagón desde el suelo lateral).
Las palancas reflejan el bloqueo de salida por puertas y se actualizan con las señales de velocidad
objetivo, freno de emergencia y checkpoint. El salto conserva la velocidad horizontal de la
plataforma cuando se realiza dentro del tren en marcha; si el jugador cae por debajo de `y=-3`
reaparece automáticamente en el punto seguro del vagón. Con el tren descarrilado el freno de
emergencia puede liberarse pero no enclavarse, y el arrastre de la marcha se rechaza mientras la
salida esté bloqueada, el tren descarrilado o espere al carguero.
También hay un corredor provisional `TrackCorridor` con balasto, dos raíles, traviesas y franjas
laterales transitables de 1,9 m a ambos lados de la vía, situadas 0,55 m por debajo del piso del
vagón para que el tren quede elevado sobre la vía y los raíles no se vean dentro del tren; la franja
izquierda deja el hueco del andén de Pinoazul para no solaparlo. Las señales de vía, los marcadores, el letrero de velocidad, el apartadero y el tren de carga se
bajaron en la misma medida para mantener la alineación, y la losa del andén se prolongó hasta el
nivel del suelo lateral. Todo el corredor es blockout simple hasta el hito de mundo/arte.

**Progreso (recalibración de marcha y distancias):** el HUD, la consola, las palancas y el letrero
de velocidad usan ahora **km/h** como unidad principal (la consola conserva además distancias y la
guía de parada). La marcha se calibró a escala de tren de montaña: velocidad máxima 40 km/h,
crucero inicial 15 km/h, escalón de palanca 5 km/h, aceleración 0,6 m/s², freno de servicio
1,1 m/s² y freno de emergencia 1,8 m/s² (distancia de frenado desde 40 km/h ≈ 56 m). La ruta de
prueba pasa a **2 km**: Puerto Bruma (0 m), Pinoazul (1.500 m) y fin de trayecto (2.000 m), con 20
bloques visibles de 100 m, bloque de despeje final, zona de límite 20 km/h entre 1.100 y 1.300 m
con letrero en 900 m, carguero circulando a 14,4 km/h desde 900 m y apartadero 1.300–1.600 m.
Mientras se conduce, el HUD muestra una guía explícita de la próxima parada: distancia (`1.5 km`),
`Aproximando a …` con velocidad máxima recomendada, `Frenando para parar en …` cuando actúa el
frenado automático de aproximación y `Parada en Pinoazul` al detenerse; en caso de exceso avisa
`¡Frena!`. Las cifras anteriores de 600/800 m y m/s quedan sustituidas por esta recalibración.
Las pruebas `valdorya/tests/test_speed_and_stop_guidance.gd` (unidades, escala, ruta y secuencia de
guía de parada) y `valdorya/tests/test_full_route_cruise.gd` (crucero inicial de 15 km/h hasta
Pinoazul sin incidentes, unos 359 s simulados) reproducen la calibración; captura de control en
`/tmp/opencode/cab_controls_overview.png`.

**Criterio de salida:** una partida puede avanzar, frenar, obedecer señales, esperar y pasar con
seguridad al tren de carga, y recuperarse tras un descarrilamiento. El riesgo de curvas jugables queda
explícitamente fuera del Hito 3 y se abordará en el Hito 7.

### Hito 4 — Estaciones, puertas y pasajeros

- [x] Crear un andén de prueba y alinear/detener el tren en él.
- [x] Implementar la secuencia de parada: freno seguro, control de puertas y confirmación
  antes de partir.
- [x] Permitir que cualquier tripulante opere el control de puertas.
- [x] Añadir puertas en ambos lados con control por lado desde la cabina y junto a cada puerta.
- [x] Permitir abrir puertas durante el viaje; añadir viento, sonido y movimiento de cortinas y
  papeles, sin expulsar a pasajeros o jugadores.
- [x] Crear pasajeros que suban y bajen al detenerse y abrir las puertas.
- [x] Añadir interacción de diálogo breve con opciones, disponible para cualquier rol.
- [x] Crear a Lía, aprendiz de correo, y la entrega recurrente.
- [x] Crear a la campanera de Pinoazul como vieja amiga de Mara.
- [x] Añadir respuesta de la campana y reactivación del primer farol.

**Progreso (primer incremento):** hay un andén de blockout de 28 m en Pinoazul, en el lado izquierdo
del vagón (`x` de −6,5 a −1,8 m en la escena), con superficie a `y=0`, borde amarillo, banco y cartel
«PINOAZUL». El tren ya se detiene alineado con el andén al llegar a la estación. El vagón tiene
huecos practicables de 1,4 m en ambas paredes laterales con dos hojas deslizantes por lado y
colisión que se deshabilita a partir del 50% de apertura. La palanca central inicial (`WagonBody/PrototypeLever`)
se sustituyó en el cuarto incremento por un control de puertas junto a la puerta, operable sin
restricción de rol ni de puesto de conducción: al llegar a Pinoazul el bloqueo de
salida impide acelerar desde cabina hasta completar la secuencia «abrir puertas → cerrar puertas →
confirmar salida»; cerrar exige esperar a que terminen de deslizarse y el HUD/la consola indican el
bloqueo y el paso pendiente. Volver a abrir tras confirmar reactiva el bloqueo. La restauración de
checkpoint y el descarrilamiento cierran las puertas y reinician el estado de estación; el
interbloqueo se expone mediante `PrototypeTrainDepartureInterlock`. Las puertas también pueden
abrirse o cerrarse en marcha: al hacerlo con el tren en movimiento suenan un viento en bucle y un
deslizamiento provisionales, se mueven cortinas y papeles por animación y sin impulsos físicos, y
se comprobó con una prueba headless que el jugador no sale despedido ni pierde el piso (salir
voluntariamente por la puerta en marcha aún no tiene recuperación específica). La consola de cabina
muestra `SALIDA BLOQUEADA` junto al paso pendiente y, fuera de esa secuencia, el estado de puertas.
Los dos WAV nuevos son mono a
22,05 kHz generados para el prototipo (picos de −18 dBFS para el viento y −14 dBFS para la puerta);
su volumen y encaje artístico siguen pendientes de escucha manual, igual que el audio de señales del
Hito 3. Las puertas todavía no se sincronizan por red (multijugador sigue pospuesto) y Lía, la
campanera y el farol quedan para los siguientes incrementos. Capturas de control en
`/tmp/opencode/station_doors_interior.png` y `/tmp/opencode/station_doors_platform.png`.

**Progreso (segundo incremento):** `StationPassengers` en la escena principal instancia
`PrototypePassengerService` con tres pasajeros de blockout: Nora viaja a bordo y baja en Pinoazul,
mientras Elena y Tomás esperan en el andén y suben al abrirse las puertas. Cada pasajero
(`PrototypePassenger`) modela espera, embarque, a bordo, desembarque y estancia en el andén; la
secuencia solo empieza con el tren detenido en su estación, el servicio de puertas activo y el
hueco practicable (puertas abiertas al menos al 50%), y los traslados recorren los puntos del andén,
el umbral y el interior con retardo escalonado, balanceo de caminata y seguimiento del vagón. Si las
puertas se cierran a mitad de un traslado, el pasajero vuelve a su lado de origen por debajo del 50%
de progreso o completa el cruce por encima de ese umbral; la restauración de checkpoint reinicia
estados, posiciones y contadores. Las pruebas `valdorya/tests/test_station_doors_passengers_smoke.gd`
y `valdorya/tests/test_station_passenger_gating.gd` cubren viaje, apertura, interrupción,
reapertura, embarque/desembarque, salida, checkpoint y espera a pasajeros antes de confirmar;
capturas de control en
`/tmp/opencode/station_passengers_waiting.png`, `/tmp/opencode/station_passengers_boarding.png` y
`/tmp/opencode/station_passengers_interior.png`. Los pasajeros aún no tienen colisión entre sí y
el diálogo se añadió en el incremento siguiente; la calibración auditiva manual sigue pendiente.

**Progreso (tercer incremento):** cada pasajero incorpora un `PrototypeDialogueSpeaker`
(`Interactable` en la capa 2, detectado por el rayo de interacción) y los tres tienen una
conversación breve definida en `PrototypeDialogueCatalog`: Nora, Elena y Tomás abren con una
línea y dos o tres opciones, algunas ramifican a una respuesta concreta y otras despiden
directamente. El grafo (`PrototypeDialogue`/`PrototypeDialogueLine`/`PrototypeDialogueOption`)
emite `option_selected` con id de diálogo, línea, opción y acción para enlazar más adelante
encargos o la entrega de Lía. El panel inferior (`PrototypeDialoguePanel`) muestra hablante,
texto y opciones numeradas; se elige con ratón, teclas 1–9, foco/Intro o se cierra con Esc. El
hablante no comprueba rol ni tipo de controlador: cualquier nodo con `open_dialogue` puede
conversar, y el jugador expone ese método para toda la tripulación. Mientras hay diálogo se
bloquean movimiento, mirada y controles del tren, se libera el ratón y Esc no abre la pausa; al
cerrarla se recupera el control y la restauración de checkpoint cierra cualquier diálogo activo.
La prueba `valdorya/tests/test_dialogue_interaction.gd` cubre el catálogo, los hablantes, la interacción por
rayo, un interactor genérico sin rol, opciones, teclado, bloqueo de controles, pausa y checkpoint;
capturas de control en `/tmp/opencode/dialogue_prompt.png`,
`/tmp/opencode/dialogue_options.png` y `/tmp/opencode/dialogue_response.png`. Lía, la campanera y
el farol quedan pendientes.

**Progreso (cuarto incremento):** `PrototypeDoorControl` sustituye el uso de la palanca central:
al acercarse a la puerta cerrada o al panel de pared «PUERTAS» (con LED de estado) y pulsar `E` se
abren o cierran las puertas; el panel también es accesible desde el andén. Al abrir, la zona de
interacción de la puerta se desactiva para no interceptar el paso ni el diálogo con pasajeros, y
se reactiva al cerrar. Se conserva la secuencia de estación abrir → cerrar → confirmar salida y
`operate_central_lever()` como compatibilidad; `PrototypeLever` queda en el repositorio para el
futuro, pero ya no está colocado en el vagón. El panel de diálogo se rediseñó siguiendo la skill
`game-ui-ux`: caja inferior compacta que se ajusta al contenido (560 px de ancho, 223 px de alto
con tres opciones y 157 px con una), tipografía y márgenes reducidos, foco visible, navegación
circular entre opciones y sin cubrir la pantalla. Pruebas `valdorya/tests/test_door_control.gd` y
`valdorya/tests/test_dialogue_interaction.gd`; capturas de control en `/tmp/opencode/door_control_closed.png`,
`/tmp/opencode/door_control_open.png`, `/tmp/opencode/dialogue_prompt.png`,
`/tmp/opencode/dialogue_options.png` y `/tmp/opencode/dialogue_response.png`.

**Progreso (quinto incremento):** el vagón tiene puertas en ambos lados (hueco derecho con colisión
y hojas propias) y cada lado mantiene estado, progreso, bloqueador, panel de pared y LED
independientes. En cabina hay dos interruptores etiquetados `IZQ` y `DER` que abren, cierran y
confirman la salida del lado elegido; junto a cada puerta se mantiene el panel interior/exterior y
la interacción `E` sobre la puerta cerrada. En Pinoazul el andén y el servicio de pasajeros usan el
lado izquierdo: abrir el lado derecho no libera el interbloqueo de salida hasta completar la
secuencia izquierda abrir → cerrar → confirmar; el lado derecho puede abrirse o cerrarse en
cualquier momento; la confirmación de salida espera a que el servicio de pasajeros esté completo
y, si quedan transferencias pendientes, el control reabre las puertas en lugar de confirmar. El
tablero de cabina muestra `FRENO EMERG.` cuando el freno de emergencia está aplicado. La prueba
`valdorya/tests/test_cab_controls_and_corridor.gd` cubre la palanca de marcha por
rayo, `E` y clic-arrastre vertical, el freno de emergencia enclavado en marcha y parado, el bloqueo
por estación, los interruptores de puertas por lado, el panel y la puerta derechos, la secuencia de
estación, el corredor rebajado y el salto; capturas de control en
`/tmp/opencode/cab_controls_overview.png`, `/tmp/opencode/cab_throttle_prompt.png`,
`/tmp/opencode/cab_brake_prompt.png`, `/tmp/opencode/right_door_open.png` y
`/tmp/opencode/corridor_rails_walkway.png`.

**Progreso (sexto incremento):** Lía viaja a bordo como aprendiz de correo y baja en Pinoazul con
su bolsa; Inés, la campanera, espera en el andén junto a la campana y el primer farol. El servicio
`PrototypeFirstDeliveryService` coordina la primera entrega: Lía e Inés tienen diálogos propios
antes y después de la entrega, y al elegir entregar la carta de Mara desde el diálogo de Inés la
campana deja de estar muda (suena un tañido provisional, se balancea y permite volver a tocarla con
`E`) y el farol se enciende con luz cálida y rótulo `FAROL ENCENDIDO`. Si la entrega se pide antes
de que Lía termine de bajar, queda pendiente y se resuelve al llegar al andén; la restauración de
checkpoint devuelve campana, farol, entrega y diálogos a su estado inicial manteniendo el contador
de entregas de la sesión. Las pruebas de `valdorya/tests/test_first_delivery.gd` cubren viaje,
diálogos, entrega, campana, farol y checkpoint; capturas de control en
`/tmp/opencode/delivery_platform_before.png`, `/tmp/opencode/delivery_ines_dialogue.png`,
`/tmp/opencode/delivery_ines_thanks.png` y `/tmp/opencode/delivery_platform_after.png`. El sonido
de la campana es provisional y queda pendiente de calibración auditiva manual.

**Criterio de salida:** la tripulación completa una parada, deja bajar/subir pasajeros, conversa
con Lía y termina la primera entrega. **Cumplido en el blockout actual** con la entrega de la carta
de Mara a Inés, la respuesta de la campana y el encendido del primer farol.

### Hito 5 — Misiones, dinero y tiendas

- [x] Crear objetivos de misión con estado claro: aceptar, completar y cobrar.
- [x] Implementar bolsa de correo y entrega de la carta de Mara.
- [ ] Añadir encargos opcionales de habitantes y pasajeros.
- [x] Crear un fondo de dinero compartido por la tripulación.
- [ ] Añadir tienda sencilla disponible en la estación.
- [ ] Vender carbón, repuestos básicos y una mejora/decoración local.
- [ ] Añadir reparación de emergencia temporal cuando falte dinero para una pieza esencial.
- [ ] Ajustar recompensas y precios para que las misiones principales permitan continuar sin
  repetir trabajos por obligación.

**Progreso (primer incremento):** `PrototypeMissionService` gestiona la primera misión,
«La carta que esperaba la vía», con estados claros `AVAILABLE → ACTIVE → COMPLETED → CLAIMED`.
Lía lleva ahora una bolsa de correo visible y ofrece aceptar el encargo en su diálogo a bordo;
al entregar la carta a Inés la misión pasa a completada y el diálogo posterior de Inés permite
reclamar la recompensa. Al cobrarla se ingresan **120 monedas** en el fondo compartido
(`get_shared_money()` / `get_fund_text()`), que solo puede cobrarse una vez por entrega. El HUD
muestra el objetivo actual y el fondo (`Misión: …` / `Fondo: 0 monedas`); tras el cobro, Inés pasa
a su diálogo de recompensa ya pagada. La restauración de checkpoint reinicia misión, entrega y
diálogos pero conserva el fondo compartido (como el daño), de modo que el dinero persiste entre
intentos. La prueba `valdorya/tests/test_missions_and_fund.gd` cubre aceptación, entrega,
cobro único, HUD y checkpoint; el resto de la tienda, encargos opcionales y reparación de
emergencia queda para los siguientes incrementos.

**Criterio de salida:** completar la primera misión acredita dinero compartido y permite comprar
algo útil sin riesgo de bloquear la partida.

### Hito 6 — Carbón, averías y reparaciones

- [ ] Añadir reserva de carbón y un indicador comprensible.
- [ ] Permitir reponer carbón en estaciones.
- [ ] Dar al Fogonero tareas breves de atención a la caldera durante algunos trayectos.
- [ ] Implementar estados para frenos, caldera, faroles y acoples.
- [ ] Crear avisos visuales/sonoros antes de fallos importantes.
- [ ] Permitir caminar hasta el componente afectado y repararlo con una interacción corta.
- [ ] Dar ventaja al Mecánico sin impedir que otros jugadores colaboren.
- [ ] Sincronizar averías y reparaciones entre clientes.
- [ ] Probar que una avería no impida llegar a una estación ni continuar en solitario.

**Criterio de salida:** una falla avisada se reconoce, se repara en el tren y su resultado es
igual para toda la tripulación.

### Hito 7 — Eventos de ruta y peligros

- [ ] Crear una curva de prueba con letrero de velocidad máxima.
- [ ] Afinar el aviso, el balanceo y el umbral de descarrilamiento.
- [ ] Crear un evento de desprendimiento que avise de piedras en la vía.
- [ ] Detener el tren antes del obstáculo y asegurar frenos.
- [ ] Permitir que cualquier integrante salga con una pala y limpie la vía.
- [ ] Permitir al resto hacer guardia o esperar sin obligar a realizar una tarea simultánea.
- [ ] Ajustar el evento a 1–4 jugadores y a la opción de ayudante NPC.
- [ ] Verificar que abrir una puerta a velocidad alta sea una decisión de ambiente, no una
  muerte o caída injusta.
- [ ] Alternar calma, aviso, evento y respiro; no encadenar peligros continuamente.

**Criterio de salida:** curva y desprendimiento se entienden por sus avisos, se pueden superar
en solitario y cooperativo, y sus consecuencias son recuperables.

### Hito 8 — Roles y juego en solitario

- [ ] Implementar las cuatro especialidades propuestas:
  - [ ] Maquinista: velocidad, freno y silbato.
  - [ ] Fogonero/Mecánico: carbón, presión e inspección/reparación.
  - [ ] Señalero/Cartógrafo: semáforos, tráfico, mapa y desvíos.
  - [ ] Afinador de ruta: Resonancia, faroles y anomalías.
- [ ] Dar a cada especialidad una herramienta propia y ventajas pequeñas.
- [ ] Permitir que cualquier integrante apoye tareas de otro rol.
- [ ] Permitir elegir/cambiar especialidad en estaciones.
- [ ] Añadir mejoras de herramientas con dinero del fondo común.
- [ ] Permitir combinar varios puestos cuando hay menos de cuatro jugadores.
- [ ] Añadir ayudante NPC opcional para partidas en solitario.
- [ ] Si se desactiva el NPC, simplificar tareas rutinarias sin quitar decisiones al jugador.

**Criterio de salida:** las especialidades se sienten distintas, pero ninguna composición de
grupo bloquea misiones.

### Hito 9 — Arte 3D en Blender

- [ ] Acordar escala en metros, proporciones del jugador y dimensiones de vagones/puertas.
- [ ] Aprobar una referencia visual de cuento alpino: hierro oscuro, madera, cobre, latón,
  carbón y luz cálida.
- [ ] Crear primero una versión blockout y probarla en primera persona en Godot.
- [ ] Modelar una cabina modular con palancas, medidores, caldera y espacio de circulación.
- [ ] Modelar un vagón de pasajeros y un vagón panorámico modular.
- [ ] Modelar la locomotora exterior y separar piezas importantes para animación/daño.
- [ ] Modelar bogies/ruedas, acoples, puertas, señales, palanca, pala y objetos de estación.
- [ ] Crear un personaje jugador estilizado y animaciones de caminar, interactuar, palear y
  operar controles.
- [ ] Crear Lía, la campanera y una tripulación de tren de carga con assets reutilizables.
- [ ] Crear kits de entorno: rieles, durmientes, postes, andenes, rocas, pinos y elementos de
  montaña.
- [ ] Exportar modelos como `.glb` e importarlos con escala, materiales, colisiones y nombres
  verificados.
- [ ] Registrar procedencia y licencia de todo asset externo.
- [ ] Optimizar detalle, materiales y colisiones después de probarlo en Godot.

**Criterio de salida:** el tren se reconoce desde fuera y sus espacios de primera persona son
legibles, cómodos y compatibles con las interacciones.

### Hito 10 — Interfaz, audio y accesibilidad

- [ ] Crear HUD mínimo: velocidad actual, límite próximo, estado del semáforo, carbón,
  objetivo y avisos.
- [ ] No comunicar peligros solo con color; combinar icono/texto/forma y sonido.
- [ ] Crear subtítulos y ajustes de tamaño de texto/contraste.
- [ ] Añadir controles de intensidad de balanceo y sacudidas de cámara.
- [ ] Crear buses separados para música, efectos, ambiente e interfaz.
- [ ] Añadir sonidos de vapor, carbón, frenos, semáforos, silbato, puertas y viento.
- [ ] Añadir feedback visual y sonoro para reparar, entregar correo, completar una misión y
  reactivar una campana.
- [ ] Añadir música adaptable de manera moderada para viaje, peligro y llegada.

**Criterio de salida:** el jugador entiende el estado del tren sin leer una interfaz saturada y
puede reducir los efectos de movimiento.

### Hito 11 — Contenido narrativo y expansión

- [ ] Implementar el prólogo de Puerto Bruma.
- [ ] Completar la misión *La carta que esperaba la vía*.
- [ ] Añadir la campanera de Pinoazul y el primer farol local.
- [ ] Crear una tripulación de tren de carga recurrente.
- [ ] Desarrollar Campanario del Viento, Lago de los Reflejos y Nievehonda como paradas
  posteriores.
- [ ] Introducir gradualmente el misterio de la Cumbre del Alba.
- [ ] Añadir conversaciones breves y encargos de pasajeros recurrentes.
- [ ] Ampliar el tren con vagones, decoración y mejoras funcionales.

**Criterio de salida:** cada nueva parada añade una señal, personaje o situación que expande el
misterio y no repite exactamente el mismo evento.

### Hito 12 — Pruebas, rendimiento y entrega

- [ ] Abrir/importar el proyecto desde la versión de Godot objetivo sin errores.
- [ ] Probar arranque y escenas principales.
- [ ] Probar movimiento, colisiones e interacción a distintas tasas de fotogramas.
- [ ] Probar una sesión con 1, 2 y 4 jugadores.
- [ ] Probar pérdida de conexión, autoridad del tren y recuperación de estado.
- [ ] Probar los casos de señal roja, exceso de velocidad, avería, reparación y desprendimiento.
- [ ] Verificar checkpoint de última estación al descarrilar.
- [ ] Verificar que la economía no genere bloqueos.
- [ ] Revisar visualmente cada escena en ejecución y tomar capturas de los hitos.
- [ ] Medir rendimiento y reducir geometría, materiales, luces y efectos si hace falta.
- [ ] Preparar instrucciones para ejecutar el proyecto y registrar limitaciones conocidas.

## 6. Orden recomendado de ejecución

1. **Verificar herramientas y proyecto existente.**
2. **Primera persona + blockout de un vagón.**
3. **Prueba de red con anfitrión y cliente.**
4. **Control del tren, señales y tráfico de carga.**
5. **Estación, puertas, pasajeros y primera misión.**
6. **Carbón, averías, tiendas y economía.**
7. **Curvas, descarrilamiento y desprendimientos.**
8. **Modelos finales, animación, audio y pulido.**
9. **Pruebas de 1–4 jugadores y preparación de la siguiente ruta.**

El arte final puede avanzar en paralelo solo después de aprobar escala y blockout; no se deben
detallar vagones cuya distribución jugable todavía está cambiando.

## 7. Dependencias y riesgos

| Riesgo | Medida prevista |
|---|---|
| El movimiento del tren marea en primera persona | Balanceo marcado como opción por defecto, con ajuste para reducir movimiento |
| Una interacción no se sincroniza igual entre jugadores | Probar red antes de crear muchas misiones y mantener autoridad clara del tren |
| Los peligros se sienten injustos | Letreros, avisos progresivos, tutorial sin castigo y reinicio en última estación |
| Una reparación o la falta de dinero bloquea el viaje | Parche de emergencia y repuestos esenciales en todas las estaciones |
| Hay demasiadas tareas simultáneas | Pocos eventos por trayecto, escalado a jugadores y ayudante NPC opcional |
| Los modelos se construyen a escala incorrecta | Fijar metros y validar el blockout desde la cámara del jugador |
| El ejecutable no está disponible en terminal | Localizar su ruta o integrar la aplicación antes de automatizar pruebas |
| El juego público por Internet necesita infraestructura | Probar primero host/cliente; decidir relay/lobby después, sin instalar servicios de pago aún |

## 8. Instalaciones y herramientas externas

**No hace falta instalar nada más para empezar el prototipo.** El proyecto declara Godot 4.8,
Forward Plus y Jolt; `godot` y `blender` ya se pueden invocar desde `~/.local/bin`. Sigue pendiente
confirmar Blender MCP para exportar modelos desde el flujo integrado.

Un servicio externo de lobby/relay solo se evaluará cuando la prueba host/cliente esté lista y
sepamos si queremos partidas públicas por Internet. Se consultará antes de instalar plugins,
paquetes o servicios de pago.

# Vantix AC

[English](README.md) · **Español**

Anticheat gratuito para servidores FiveM, especializado en anti-spoof y con un menú de administración completo. Tiene muchas reglas para encontrar cheaters y funciona solo, sin ESX, QBCore ni ningún otro framework.

https://github.com/user-attachments/assets/ed77ce27-804e-4867-b045-6a98fef17ce6

[Míralo a máxima calidad en YouTube](https://www.youtube.com/watch?v=D6vYbCz3rcI)

> **Estado: 0.1.1, en desarrollo.**

![El panel de Vantix AC](docs/panel.jpg)

| | |
|:-:|:-:|
| ![Un tramposo baneado, con las reglas que lo cazaron](docs/detections.jpg) | ![Pantallas de los jugadores en vivo](docs/screens.jpg) |
| ![Avisos de Discord con una captura como prueba](docs/discord.jpg) | ![ESP, cámara libre, espectar y el tag de Staff](docs/ingame.jpg) |

## Qué hace

- **Detecciones en el servidor**: entidades y explosiones en lista negra, explosiones lejos de quien las crea, objetos pegados a otros jugadores, spam de vehículos, peds y objetos, daño imposible, disparos con un arma que no lleva en la mano, daño a muchos jugadores a la vez, balas mortales que no hacen daño, armas prohibidas, dar o quitar armas a otros jugadores, spam de partículas y proyectiles, teletransporte (también el que aterriza junto a otro jugador), velocidad y subidas imposibles, invencibilidad, ráfagas de táser, datos de estado enormes para saturar a los demás, eventos trampa y límite de frecuencia por evento.
- **Puntería, vista desde el servidor**: el servidor conoce hacia dónde mira la cámara de cada jugador por la propia sincronización del juego, sin preguntar a nuestro script. Con eso detecta impactos sobre alguien que queda fuera de su cámara (silent aim, magic bullet), y además cuenta tiros a la cabeza a mucha distancia con armas sin mira y la proporción de tiros a la cabeza.
- **Cámara, vista desde el servidor**: si el juego está cargando el mapa lejos del cuerpo del jugador, su cámara está en otro sitio. Si ese sitio es otro jugador, lo está observando; si no hay nadie, es una cámara libre. Necesita un FXServer reciente (artefacto 12882 o posterior); en uno anterior esta comprobación no se ejecuta.
- **Comprobaciones en el cliente**: noclip, invisibilidad, cámara libre, espectar sin permiso, visión térmica, multiplicador de daño, impactos sin apuntar (silent aim), impactos a través de paredes, la mira que salta sola al objetivo o no se despega de él (aimbot), disparos en el instante en que la mira toca a alguien o sin pulsar el gatillo (triggerbot), precisión imposible a distancia, cadencia de disparo imposible, retroceso eliminado, munición infinita, supersalto, vehículo invencible, con la potencia modificada o más rápido de lo que su modelo permite, cuerpos agrandados para acertar más fácil, armas cuyo daño o cadencia cambia a mitad de sesión, balas explosivas, personaje encogido, resistencia infinita, no poder caerse, todos los jugadores marcados en el mapa y recursos inyectados o detenidos. Un estado que se mantiene cuenta como una sola detección, dure lo que dure. Solo suman riesgo y aportan pruebas: el cliente nunca decide una sanción. Si las comprobaciones dejan de ejecutarse mientras el cliente sigue respondiendo, también se detecta.
- **Rastros de menús conocidos**: comandos e imágenes que cargan los menús de trampas públicos, la matrícula que estampan en los vehículos que crean, jugar con un modelo de animal y nombres con publicidad de cheats o con HTML. La lista está en `server/signatures.lua` y solo lleva nombres que un script normal no usaría.
- **Señales combinadas**: tres detecciones de tipos distintos en cinco minutos cuentan como una detección más. Un cheat suele disparar varias cosas a la vez; un falso positivo, casi nunca.
- **Pruebas antes de sancionar**: antes de expulsar o banear se saca una captura de la pantalla del jugador (se espera como mucho 3 segundos) y queda unida a la detección. Las detecciones graves que solo se registran también llevan captura.
- **Reportes de jugadores**: con `/report` se abre un menú con categorías (jugador, bug, ayuda, otro). Llegan al panel y a Discord. Al atender uno, el staff va directo al jugador en noclip. Si tres jugadores distintos reportan al mismo en diez minutos, pasa a observación; un reporte nunca sanciona por sí solo.
- **Servicio**: el panel solo funciona estando de servicio. Fuera de servicio no enseña nada ni llegan avisos de detecciones, y al salir se apagan el ESP, la cámara libre, el espectador y el tag.
- **Tag de Staff**: quien está de servicio puede llevar STAFF en rojo sobre la cabeza, desde Visual o con `/tag`. Se quita solo al activar el noclip o hacerse invisible.
- **Anti-spoofing**: baneo por identificadores, tokens de hardware y marcador persistente; detección de cuentas alternativas por hardware compartido y de cambios de hardware entre sesiones; antigüedad de la cuenta de Discord. Además guarda una huella del equipo que un spoofer no cambia (tarjeta gráfica, fuentes instaladas, zona horaria) y avisa cuando una cuenta recién creada llega desde un equipo igual al de un baneado. Es un indicio para el staff, nunca un baneo.
- **Eventos trampa por framework**: los eventos de ESX, QBCore y vRP que los generadores de dinero disparan a ciegas son trampas en los servidores que no usan ese framework ni ese script. Quien los dispara es expulsado, y baneado si se repite en una semana.
- **Blindaje del servidor**: comprueba los ajustes de FXServer que cierran familias enteras de trampas y te dice qué línea falta en `server.cfg`.
- **Riesgo acumulado**: cada detección suma puntos que decaen con el tiempo. Al pasar los umbrales el jugador entra en observación, es expulsado o baneado. Solo la evasión de baneo banea con una única detección: las entidades y explosiones en lista negra y los eventos trampa expulsan la primera vez y banean si se repite en una semana.
- **El lag no es una trampa**: mientras el ping de un jugador es alto, y unos segundos después, las detecciones de velocidad, vuelo y teletransporte piden el doble de muestras y suman la mitad de riesgo. Nunca se apagan, porque el lag también se puede fingir.
- **Lee tus scripts**: al arrancar, y cada vez que se inicia un recurso nuevo, lee los scripts del servidor para saber qué hace a propósito. Si tu menú de administración tiene noclip, un trabajo usa un arma de la lista negra o un script registra de verdad un evento trampa, lo tiene en cuenta en vez de tratarlo como un cheat.
- **Staff protegido**: quien tiene rol en el panel o el rol de staff de tu Discord no es detectado por noclip, invisibilidad, invencibilidad ni cámara. Si salta algo más grave se avisa en Discord con una captura como prueba, pero nunca se le sanciona de forma automática.
- **Roles fijos**: Dev, Head Admin, Admin, Moderador y Ayudante. Solo Dev y el dueño ven Reglas, Discord y Ajustes. Head Admin puede añadir al equipo a gente de rango inferior al suyo. Nadie puede actuar sobre alguien de su mismo rango o superior.
- **Registros de Discord**: un webhook por categoría, con cola y reintentos.

## Requisitos

- Servidor FiveM con OneSync activado.
- Opcional: [oxmysql](https://github.com/overextended/oxmysql). Si no está, los datos se guardan en archivos JSON dentro de `data/`.

## Instalación

1. Descarga `vantix-ac.zip` de la [última versión](https://github.com/krrr002/vantix-ac/releases/latest) y descomprímelo en `resources`. La carpeta tiene que llamarse `vantix-ac`: el recurso no arranca con otro nombre. Si usas Code > Download ZIP, cambia `vantix-ac-main` por `vantix-ac`.
2. Añade a `server.cfg`:

   ```
   ensure vantix-ac
   add_ace group.admin vantix.owner allow
   ```

   También puedes poner tu identificador en `Config.owners` dentro de `config.lua`.
3. Reinicia el servidor. Las sanciones están activas desde el primer arranque.

El panel y los mensajes salen en español. Para inglés, pon `Config.locale = 'en'` en `config.lua`.

## Primeros pasos

Todo se maneja con el comando `vantix`, desde la consola o dentro del juego:

| Comando | Qué hace |
|---|---|
| `vantix status` | Versión, jugadores y si la entrada está cerrada |
| `vantix webhook detections <url>` | Conecta un webhook de Discord |
| `vantix role <id> <rol>` | Asigna un rol (`helper`, `mod`, `admin`, `headadmin`, `dev`, `none`) |
| `vantix duty` | Entra o sale de servicio |
| `vantix ban <id> <30m/12h/7d/perm> [motivo]` | Banea a un jugador conectado |
| `vantix unban <ID de baneo>` | Retira un baneo |
| `vantix exempt <id> <regla o grupo> [minutos]` | Exime a un jugador de una detección |
| `vantix wipe <id>` | Borra todas las entidades creadas por un jugador |
| `vantix lock on/off` | Cierra el servidor a cuentas nuevas |
| `vantix harden` | Repasa los ajustes de FXServer que frenan cheats |

## Staff de Discord

Los webhooks no pueden leer roles, así que hace falta un bot:

1. Crea una aplicación en el portal de desarrolladores de Discord, añádele un bot y mételo en tu servidor de Discord. No necesita ningún permiso especial.
2. Pon su token en `server.cfg`. El token nunca se escribe en el panel ni se guarda en los datos del recurso:

   ```
   set vantix_discord_bot "TOKEN"
   ```

3. En el panel, Ajustes > Staff de Discord: escribe el ID del servidor de Discord, carga los roles y elige el del staff. Opcionalmente, elige qué rol del panel reciben.

Los jugadores tienen que tener Discord vinculado a FiveM para que se les reconozca.

## Panel

Se abre con **F11** (se cambia en los ajustes del juego, en Asignación de teclas > FiveM) o con el comando `vantixpanel`. Solo lo ve quien tiene el permiso de abrirlo.

Secciones: Inicio, Jugadores, Buscador (todos los jugadores que han pasado por el servidor, conectados o no, con opción de banearlos aunque no estén), Detecciones, Reportes, Pantallas (en vivo, capturas y grabaciones), Visual (ESP y cámara libre), Baneos, Registro, Equipo, Reglas, Discord y Ajustes. Cada acción se comprueba en el servidor contra los permisos y el rango de quien la pide.

Las grabaciones duran como mucho un minuto y se suben al webhook de la categoría "Grabaciones y capturas" (o al de detecciones si no hay otro). El enlace que devuelve Discord queda en el panel para copiarlo y descargar el vídeo. Sin webhook no se puede grabar. El botón "Clip 20 s", en la pantalla ampliada y en la ficha del jugador, graba veinte segundos y los envía sin tener que pararlo.

En la cámara libre tu personaje queda oculto e invulnerable. Con Intro te llevas el personaje a donde está la cámara; con Retroceso sales y vuelves a donde estabas.

### Reportes

El comando se cambia o se quita en `config.lua`:

```lua
Config.reportCommand = 'report' -- false para no registrar ningún comando
```

La sección Reportes del panel tiene dos listas: Pendientes y Atendidos. Cada reporte enseña quién lo envía y el motivo. **Atender** lo pasa a Atendidos, avisa al jugador y te lleva a su lado en noclip, para que no te vea aparecer; sales del noclip con Retroceso. Desde Atendidos se puede **reabrir** o **pedir ayuda**, que lo devuelve a Pendientes y avisa al resto del equipo.

Los ayudantes ya pueden ver y atender reportes. Para tenerlos también en Discord, conecta un webhook en Discord > Reportes de jugadores.

Si tu menú de administración tiene su propio noclip, puedes hacer que se use ese en vez del de Vantix AC. En un script de cliente:

```lua
AddEventHandler('vantix:noclip', function()
    CancelEvent()
    -- activa aquí tu noclip
end)
```

### Tag de Staff

```lua
Config.tagCommand = 'tag' -- false para no registrar ningún comando
```

### Roles

| | Ayudante | Moderador | Admin | Head Admin | Dev |
|---|:-:|:-:|:-:|:-:|:-:|
| Ver jugadores, detecciones y baneos; espectar; advertir | ✓ | ✓ | ✓ | ✓ | ✓ |
| Reportes y tag de Staff | ✓ | ✓ | ✓ | ✓ | ✓ |
| Capturas, pantallas en vivo y grabaciones | | ✓ | ✓ | ✓ | ✓ |
| Congelar, teletransportar y notas | | ✓ | ✓ | ✓ | ✓ |
| Expulsar y baneo temporal | | ✓ | ✓ | ✓ | ✓ |
| ESP, jugadores en el mapa y cámara libre | | ✓ | ✓ | ✓ | ✓ |
| Baneo permanente, desbanear y editar baneos | | | ✓ | ✓ | ✓ |
| Vigilar, eximir y marcar falsos positivos | | | ✓ | ✓ | ✓ |
| Registro, inspector de entidades y cerrar la entrada | | | ✓ | ✓ | ✓ |
| Añadir y quitar gente del equipo (rangos inferiores) | | | | ✓ | ✓ |
| Reglas, Discord y Ajustes | | | | | ✓ |

El panel viene compilado en `web/dist`. Solo hace falta Node si quieres modificarlo:

```
cd web
npm install
npm run build
```

## Integración con otros recursos

Si un script tuyo teletransporta, da armas o crea muchas entidades, avisa a Vantix AC **desde el servidor** para que no salte por error:

```lua
exports['vantix-ac']:exempt(source, 'teleport', 5000)
```

El segundo parámetro es una regla (`teleport`), un grupo (`movement`, `entities`, `weapons`, `health`, `camera`) o `'*'`.

Si ya tienes un menú de administración, dile a Vantix AC quién es de tu equipo. Mientras esté marcado se le trata como staff: no se le detecta por noclip, invisibilidad, invencibilidad ni cámara, y nunca se le sanciona de forma automática.

```lua
exports['vantix-ac']:setStaff(source, true)
```

Para abrir el menú de reportes desde tu propio comando o tecla:

```lua
exports['vantix-ac']:openReport(source)
```

Otros exports: `flag`, `ban`, `unban`, `getRisk`, `isObserved`, `isStaff`, `hasPermission`.

El buscador enseña el personaje, el trabajo y el dinero si usas ESX, QBCore o Qbox. Con cualquier otro framework, pásale los datos que quieras ver:

```lua
exports['vantix-ac']:setPlayerInfo(source, { Trabajo = 'Policía', Rango = 'Oficial' })
```

No existe un export de cliente para eximirse, a propósito: un cheat podría usarlo.

## Privacidad

Para detectar evasiones de baneo, Vantix AC guarda los identificadores de cada jugador, sus tokens de hardware tal como los entrega FiveM y un marcador aleatorio en el equipo del jugador. También guarda un resumen (hash) de características del equipo que se leen desde la interfaz del juego: modelo de tarjeta gráfica, número de núcleos, memoria aproximada, zona horaria, idioma y fuentes instaladas. Del equipo del jugador solo sale ese hash, no los datos. Las IP no se usan para identificar a nadie. Si tu servidor está sujeto a normas de protección de datos, infórmalo a tus jugadores.

**Bloqueo de VPN.** Viene apagado. Si lo enciendes en Ajustes > Conexión, la IP de cada jugador que intenta entrar se envía a [Scamalytics](https://scamalytics.com) para saber si es una VPN, un proxy o Tor. Es el único dato que sale de tu servidor hacia un tercero, y solo con ese interruptor encendido. Scamalytics declara que no guarda las IP que se le consultan.

Hace falta una cuenta, que es gratuita hasta 5.000 consultas al mes: se pide en [scamalytics.com/ip/api/pricing](https://scamalytics.com/ip/api/pricing) y te responden por correo con tu usuario, tu clave y el servidor que te toca. Van en `server.cfg`, nunca en el panel:

```
set vantix_scamalytics_user "USUARIO"
set vantix_scamalytics_key "CLAVE"
set vantix_scamalytics_host "api11.scamalytics.com"
```

La última línea solo hace falta si en el correo te dan otro servidor. Cada IP se consulta como mucho una vez al día, y el panel enseña cuántas consultas te quedan en el mes. Sin cuenta, o si el servicio no responde, el jugador entra con normalidad.

Se rechaza lo que Scamalytics marca como VPN, proxy o Tor. Una IP de centro de datos solo se rechaza si además tiene riesgo alto, porque el juego en la nube también sale de centros de datos. El equipo no pasa por esta comprobación.

Si rechaza a alguien que no usa VPN, aparece en Ajustes > Conexión con el botón "No es una VPN": desde ese momento ese jugador entra siempre. De la IP solo se enseña la primera mitad.

## Blindaje del servidor

Hay trampas que no hace falta detectar porque FXServer puede impedirlas. `vantix harden` y Ajustes > Scripts enseñan cómo está tu servidor:

| Ajuste | Qué cierra |
|---|---|
| `set onesync on` | Sin OneSync el servidor no ve nada y casi ninguna detección funciona |
| `sv_scriptHookAllowed 0` | Entrar con Script Hook |
| `set sv_filterRequestControl 2` | Tomar el control de vehículos y entidades de otros jugadores |
| `set sv_enableNetworkedSounds false` | Sonidos a todo el servidor |
| `set sv_enableNetworkedScriptEntityStates false` | Cambios remotos de estado sobre entidades ajenas |
| `set sv_enableNetworkedPhoneExplosions false` | Explosiones por teléfono |
| `set sv_endpointPrivacy true` | Que la IP de los jugadores salga en la información pública del servidor |
| `sv_enforceGameBuild <build>` | Fallos de versiones antiguas del juego. Solo se lee al arrancar; puede dejar fuera mapas o vehículos hechos para otra versión |
| `set sv_entityLockdown relaxed` | Que los clientes creen entidades: lo único que corta de raíz los spawners. **Rompe los scripts que crean vehículos u objetos desde el cliente**; pruébalo antes |
| `set sv_pureLevel 1` | Archivos del juego modificados. También deja fuera packs gráficos y de sonido |

Vantix AC solo los comprueba. No cambia ninguno por su cuenta.

## Qué cubre de un menú de trampas, y qué no

| Función del cheat | Qué la delata | Dónde no llega |
|---|---|---|
| Aimbot que salta al objetivo | La mira gira de golpe en un fotograma y acierta; impactos fuera de la cámara vistos por el servidor | |
| Aimbot suavizado o «humanizado» | Mira pegada a un jugador en movimiento, precisión a distancia, tiros a la cabeza lejanos | Con mucho suavizado y poco campo se parece a un buen jugador. Se ve en las estadísticas con el tiempo, no al instante |
| Silent aim y magic bullet | Impactos fuera de la cámara (servidor y cliente), a través de paredes, a distancia imposible o con un arma que no lleva | |
| Triggerbot | Disparo en menos de 45 ms desde que la mira toca a alguien, o sin pulsar el gatillo | Si el cheat añade un retardo aleatorio mayor, no se distingue de una persona |
| Sin retroceso, sin dispersión | El retroceso del arma cambia a mitad de sesión; precisión imposible | La dispersión no se puede leer. Si el cheat ya estaba activo al entrar, solo queda la precisión |
| Disparo rápido, munición infinita, matar de un tiro | Cadencia, munición que no baja, daño modificado | |
| Invencibilidad | Estado de invencible, balas mortales que no hacen daño, vida por encima del máximo | |
| Noclip, vuelo, velocidad, supersalto | Movimiento imposible visto por el servidor y comprobaciones del cliente | |
| Teletransporte | Salto de posición imposible; aparte si aterriza junto a un jugador | Los teletransportes de tus scripts necesitan el export `exempt` |
| Cámara libre y espectar | El servidor ve que el mapa se carga lejos del cuerpo | Una cámara libre que no mueve la carga del mapa solo la ve la comprobación del cliente |
| ESP, wallhack, radar | **Nada.** Solo leen la memoria del juego y dibujan encima | No se puede detectar desde un recurso. Lo que se nota es lo que el jugador hace con esa información |
| Streamproof | **Nada.** El menú no sale en las capturas ni en las grabaciones | La captura enseña el juego, que es donde se ve lo que hace |
| Generador de vehículos y armas | Listas negras, spam de entidades, dar armas a otros, matrícula de un menú conocido | Un coche normal creado por un cheat es igual que uno sacado de un garaje. Lo corta `sv_entityLockdown` |
| Vehículo invencible o potenciado | Comprobación del cliente y velocidad imposible en el servidor | Colores, neones y matrículas no se vigilan |
| Generador de dinero y objetos, interceptor de eventos | Eventos trampa y límite de frecuencia por evento | **No hay arreglo genérico.** Si un script tuyo da dinero porque el cliente se lo pide, un cheat puede pedirlo. El script tiene que comprobar en el servidor distancia, trabajo y cantidad |
| Ejecutor de Lua | Recursos inyectados, comandos e imágenes de menús conocidos, latido firmado, comprobaciones que dejan de ejecutarse, eventos trampa | Un ejecutor que mete su código dentro de un recurso que ya existe no aparece como recurso nuevo. Los rastros solo cazan menús públicos conocidos; uno privado o renombrado no deja ninguno |
| Spoofer | Tokens de hardware, marcador en disco, huella del equipo, cuentas enlazadas | Una cuenta nueva en un equipo limpio es igual que un jugador nuevo. La huella del equipo es un indicio, no una prueba |
| «Bypass de anticheat» | Las sanciones salen de lo que ve el servidor. Un cheat puede callar al script del cliente, y eso también se detecta | Ningún recurso puede prometer el 100 % |

## Seguridad

Si encuentras una forma de saltarse una detección o un fallo que afecte a los servidores que lo usan, no abras un issue público: sigue [SECURITY.md](SECURITY.md).

## Limitaciones

El análisis de scripts no puede leer recursos cifrados con el sistema de escrow de Cfx; el panel los lista en Ajustes > Scripts. Para esos, usa el export `exempt`.

Ningún anticheat hecho como recurso de FiveM es infalible: todo lo que corre en el cliente se puede manipular. Por eso las sanciones automáticas salen de lo que ve el servidor, y lo que informa el cliente se trata como indicio.

## Licencia

[Vantix AC License](LICENSE). Puedes usarlo y modificarlo en tus servidores. No puedes renombrarlo, quitarle los créditos, presentarlo como otro producto ni venderlo.

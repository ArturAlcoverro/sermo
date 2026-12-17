<p align="center">
  <img src="Codex/Resources/Finishes/Sermo-mist.png" width="100" alt="">
</p>

<h1 align="center">Sermo</h1>

<p align="center">
  <strong>Dicta en tu Mac. El texto aparece donde tienes el cursor.</strong><br>
  Transcribe en el dispositivo con Parakeet o usa tu sesión de ChatGPT en Codex.
</p>

<p align="center">
  <a href="#instalar">Instalar</a> ·
  <a href="#primer-dictado">Primer dictado</a> ·
  <a href="#motores">Motores</a> ·
  <a href="#privacidad">Privacidad</a> ·
  <a href="Codex/README.md">Guía completa</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/assets/vista-previa.png">
    <img src="docs/assets/dictado.png" width="840" alt="Ejemplo de dictado. La frase «Nos vemos mañana a las diez en la oficina» aparece en la muesca mientras hablas y se pega en un mensaje al terminar.">
  </picture>
</p>

Sermo vive en la barra de menús de macOS. Mantén pulsado el atajo para dictar una frase o da dos toques para hablar con las manos libres. Puedes ver el borrador sobre la marcha, pausar la grabación y corregir nombres propios con tu diccionario.

¿Has cambiado de ventana mientras hablabas? Coloca el cursor donde quieres escribir y pulsa <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd> para recuperar el último dictado.

## Instalar

Necesitas un **Mac con Apple Silicon**, **macOS 26 o posterior**, Xcode 26 con las herramientas de Metal y [XcodeGen](https://github.com/yonaskolb/XcodeGen). La aplicación se compila desde el código fuente.

Si ya tienes Xcode, ábrelo una vez para completar la instalación. Estos comandos instalan XcodeGen con Homebrew y descargan las herramientas de Metal si aún te faltan.

```sh
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain
```

Después, desde Terminal, ejecuta lo siguiente.

```sh
git clone https://github.com/ArturAlcoverro/sermo.git
cd sermo
make run
```

La primera compilación descarga las dependencias, verifica la suma SHA-256 de [codex-asr](https://github.com/Wangnov/codex-asr) y compila MLX. Al terminar, Sermo se abre desde `~/Applications/Sermo.app`. Busca la **S** en la barra superior.

<details>
<summary>Actualizar, abrir en Xcode o usar tu certificado de desarrollo</summary>

Para actualizar, sal de Sermo y ejecuta `git pull --ff-only` y `make run` desde la carpeta del proyecto. El instalador conserva la versión anterior en `build/Previous/`.

Usa `make open-xcode` para abrir el proyecto que XcodeGen genera a partir de [project.yml](project.yml). Si solo quieres compilar, usa `make build`.

La firma local predeterminada permite probar Sermo sin configurar un equipo de desarrollo. macOS puede pedirte los permisos de nuevo tras recompilar. Si tienes un certificado de Apple Development, puedes usarlo creando `Config/Signing.local.xcconfig`, un archivo excluido de Git.

```xcconfig
SERMO_SIGN_IDENTITY = Apple Development
SERMO_TEAM = TU_TEAM_ID
```

</details>

## Primer dictado

1. Abre **S → Ajustes → General**. Permite el uso del micrófono. Autoriza **Accesibilidad** para pegar automáticamente y detectar la tecla Opción derecha.
2. Elige [cómo transcribir](#motores). Si prefieres trabajar sin conexión, selecciona **En este Mac** y descarga **Parakeet v3**.
3. En **Texto y pegado → Probar el pegado**, coloca el cursor, mantén pulsadas <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Espacio</kbd>, di una frase y suelta. Este es el atajo inicial.

Para usar una sola tecla, selecciona **Opción derecha (⌥)** en *Dictar* y **Mantener o doble toque** en *Activación*. Con esa configuración, la tecla Opción izquierda sigue libre.

| Para… | Haz esto |
| --- | --- |
| Dictar una frase | Mantén pulsada <kbd>⌥ derecha</kbd> y suelta al terminar. |
| Dictar con las manos libres | Pulsa <kbd>⌥ derecha</kbd> dos veces. Un toque más termina el dictado. |
| Pausar o terminar con el ratón | Pulsa **Ⅱ** para pausar o reanudar y **✓** para terminar. |
| Descartar la grabación | Pulsa <kbd>Esc</kbd> o **×** mientras hablas. |
| Volver a pegar el último texto | Pulsa <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd>. Puedes cambiarlo en **Texto y pegado**. |

## Motores

Cambia de motor desde la S de la barra superior o en **General**. Debajo del selector aparecen el idioma y las opciones del motor elegido. Cada dictado conserva el motor con el que empezó.

| | En este Mac | ChatGPT |
| --- | --- | --- |
| Requisitos | Descargar un modelo de voz una vez | Iniciar sesión con ChatGPT en Codex y tener conexión |
| Audio | Se procesa en el Mac | Se envía a ChatGPT al terminar |
| Idiomas | Parakeet v3, Ultra y Redux incluyen español. V2 solo admite inglés | Detección automática o idioma elegido en General |
| Corrección | Modelo local opcional con MLX | Resultado de ChatGPT |
| Si falla | El audio solo puede reintentarse en local | Puedes reintentarlo o elegir un modelo local |

> [!IMPORTANT]
> La conexión con ChatGPT es **extraoficial**. Sermo usa [codex-asr](https://github.com/Wangnov/codex-asr) y la sesión de Codex de tu Mac. El servicio puede cambiar o dejar de estar disponible. El modo local funciona sin cuenta.

**¿Por qué cambia alguna palabra al terminar?** El texto en directo es un borrador que Apple genera en el Mac con los idiomas de voz instalados. Al terminar, el motor elegido transcribe el audio completo. Ese resultado es el que se pega. Puedes desactivar el borrador en **Apariencia** sin cambiar de motor.

**¿Un nombre siempre sale mal?** En **Diccionario**, escribe por ejemplo `GitHub` como término y `git hub, guit jab` como variantes. Sermo aplica esas sustituciones en el Mac con ambos motores.

## Apariencia

<p align="center">
  <img src="docs/assets/muesca.png" width="48%" alt="Diseño completo en la muesca con texto en directo, temporizador y controles">
  <img src="docs/assets/onda.png" width="48%" alt="Diseño de solo onda en la parte inferior central">
</p>

Elige la muesca o una de las seis posiciones flotantes. Activa por separado la onda, el punto rojo, el temporizador, los botones y el texto en directo. También puedes ocultar el panel o elegir entre once iconos para el Dock.

Pulsa **Probar en pantalla** para ver el diseño durante doce segundos con texto y niveles simulados, sin abrir el micrófono.

## Privacidad

- **Audio.** Sermo graba en memoria. Si una transcripción falla, puede conservar el audio hasta cinco minutos para reintentarla. Puedes descartarlo desde el menú. Un fallo local nunca envía audio a ChatGPT.
- **Cancelación.** Pulsar <kbd>Esc</kbd> durante la grabación descarta el audio antes de enviarlo. Si la solicitud ya ha salido, Sermo intenta cancelarla y evita el pegado, pero no puede retirar el audio enviado.
- **Portapapeles.** Si cambia la aplicación activa, Sermo deja el texto en el portapapeles. Puedes elegir *Solo copiar* o restaurar el contenido anterior tras el pegado automático.
- **Historial.** Viene desactivado. El último texto queda en memoria hasta que lo reemplaces, lo olvides o salgas. Si activas el historial, se guardan en el Mac hasta 200 textos sin cifrar durante 24 horas, 7 días o 30 días.

Consulta la [guía de privacidad y funcionamiento](Codex/README.md#privacidad-y-funcionamiento) para conocer las rutas de almacenamiento y el uso de la sesión de Codex.

## Desarrollo

El proyecto usa SwiftUI y AppKit. [Codex/App](Codex/App) coordina el dictado, [Codex/Core](Codex/Core) gestiona el audio y los motores, y [Codex/UI](Codex/UI) contiene los ajustes. En [Sermo](Sermo) están los componentes nativos compartidos, incluidos los modelos locales, los atajos y el panel. [project.yml](project.yml) indica qué archivos forman parte de la aplicación.

```sh
make test
make test-menu test-clipboard test-overlay test-appearance
```

Estas pruebas usan datos de ejemplo. Para probar una transcripción real con voz sintética y Parakeet v3 ya instalado, ejecuta `make test-local`. La [guía de pruebas](Codex/README.md#compilación-y-pruebas) detalla los demás comandos y cuándo se usa la red.

Sermo integra [FluidAudio](https://github.com/FluidInference/FluidAudio) para Parakeet, [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm) para la corrección local, [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) para los atajos y [codex-asr](https://github.com/Wangnov/codex-asr) para el modo ChatGPT.

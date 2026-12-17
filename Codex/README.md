# Sermo

## Transcripción

En **Ajustes → General**, elige **ChatGPT** o **En este Mac**. Las opciones del motor elegido aparecen justo debajo del selector. También puedes cambiar el motor desde la S de la barra superior cuando no estés dictando.

- **ChatGPT** se selecciona inicialmente. Debajo del selector puedes ver el estado de la sesión de Codex y elegir el idioma del dictado.
- **En este Mac** ofrece Parakeet v3, Ultra, Redux y v2. Los tres primeros son multilingües. V2 solo reconoce inglés. Cada modo conserva su propia selección de idioma.
- Si el modelo ya está instalado puedes usarlo directamente. Para añadir uno nuevo, pulsa **Descargar** y después **Usar** si no estaba seleccionado. Los modelos de voz se guardan en la carpeta compartida de FluidAudio. Los correctores usan la caché de Hugging Face.
- La corrección local es opcional. En **Corregir el texto** puedes elegir un modelo instalado o dejar **Sin corrección**. Despliega **Correctores disponibles** para descargar otros modelos. Si el corrector falla o propone un texto muy distinto, Sermo conserva la transcripción sin corregir.
- Los archivos del modelo se cargan desde disco. Si falla el dictado con ChatGPT, puedes elegir un motor local y reintentar desde el menú. Un dictado iniciado en el Mac solo se puede reintentar en local.

## Primer dictado

1. Abre **Sermo** desde tu carpeta Aplicaciones. Puedes pulsar **Probar en pantalla** para ver el panel durante doce segundos sin abrir el micrófono.
2. En **General**, permite el micrófono. Autoriza Accesibilidad para usar la tecla Opción derecha en otras aplicaciones y pegar automáticamente. Sin ese permiso puedes usar una combinación convencional y pegar con ⌘V.
3. En **Texto y pegado**, haz clic en el campo de prueba. También puedes usar un editor de texto.
4. En **General**, elige **Dictar → Opción derecha (⌥)** y **Activación → Mantener o doble toque**. Mantén ⌥ derecha y suelta para transcribir. Para dictar con las manos libres, pulsa dos veces y vuelve a pulsar una vez para terminar.
5. Coloca el cursor en el campo que quieras y pulsa **⌥⌘V** para volver a pegar el último resultado, aunque hayas cambiado de aplicación o copiado otra cosa. Para cambiar o borrar el atajo, ve a **Texto y pegado → Pegar el último dictado**. La S de la barra de menús permite copiarlo, olvidarlo o abrir los ajustes.

Un toque aislado en reposo no inicia la grabación. Sermo espera 180 ms para reconocer una pulsación mantenida. Si sueltas antes, tienes 400 ms para dar el segundo toque. Al combinar la tecla con otra durante el dictado en manos libres se conserva la grabación. Opción izquierda sigue libre.

Para usar un atajo convencional, elige **Combinación de teclas**. En una instalación nueva la combinación inicial es ⌥⇧Espacio y el modo inicial es **Toque o mantener pulsado**. También hay modos de pulsación mantenida, toque y doble toque. Si usas Fn, concede Accesibilidad, elige «No hacer nada» para esa tecla en Ajustes del Sistema y comprueba que otra aplicación no la tiene asignada.

El panel aparece en la pantalla donde está el puntero al empezar. Puedes pausar y reanudar, cancelar con × o Esc y terminar con ✓. Durante una pausa el micrófono sigue abierto y las muestras se descartan. A los diez minutos de audio se termina el dictado automáticamente con el motor elegido. Los fragmentos de menos de 0,3 segundos se descartan.

## Apariencia

En **Ajustes → Apariencia**, la vista previa muestra el dictado con texto y niveles simulados. Pulsa **Probar en pantalla** para verlo a tamaño real. Las elecciones se guardan automáticamente.

- En **Posición**, pulsa la muesca o una de las seis marcas de la pantalla en miniatura. Sin muesca física, Sermo usa la posición superior central. Las posiciones flotantes respetan la barra de menús y el Dock.
- En **Diseño**, elige **Completo**, **Compacto** o **Solo onda**. En **Elementos** puedes combinar la onda, el punto rojo, el temporizador, los botones y el texto en directo. Cuando ocultas el texto en directo, se detiene el borrador local de **Voz e idioma** y el panel se ajusta a los elementos visibles.
- Al terminar de hablar, verás un indicador giratorio mientras llega la transcripción. Esc cancela el proceso. Si has activado los botones, al pasar el puntero sobre el indicador aparece la × para cancelar.
- En **Texto y pegado**, la opción **Mostrar el texto después de pegarlo o copiarlo** permite leer el resultado en el panel durante 1,5 segundos. El pegado es inmediato. Esta opción viene desactivada en instalaciones nuevas y se conserva al cambiar de diseño.
- Apaga **Mostrar panel** para ocultar el panel durante todo el dictado y conservar tu diseño. Los atajos, los sonidos que tengas configurados y el menú de Sermo siguen activos. Puedes consultar los errores de transcripción en ese menú.
- En **Icono del Dock** puedes elegir entre once acabados. Niebla es el predeterminado y el que se muestra en el Finder. La barra de menús conserva la S monocroma.

## Privacidad y funcionamiento

- El borrador usa `SpeechTranscriber` con los recursos de voz ya instalados en el Mac. Está configurado en español de España. En **Voz e idioma** eliges el idioma del borrador. En **General** eliges el motor que genera el resultado final y su idioma. Si falta un idioma local, puedes seguir dictando sin borrador.
- Solo con **ChatGPT**, al finalizar la aplicación entrega un WAV mono a 16 kHz a `codex-asr` por la entrada estándar. El ejecutable lee la sesión de ChatGPT de `$CODEX_HOME/auth.json` o `~/.codex/auth.json` y envía el audio a `https://chatgpt.com/backend-api/transcribe`. Esta interfaz no es pública ni tiene garantías de disponibilidad. La aplicación no solicita una clave de API, no modifica la sesión y no abre un servidor.
- Esc durante la grabación descarta el audio sin enviarlo. Durante la transcripción, Sermo intenta cancelar la solicitud e impide que se pegue el resultado. No puede retirar audio que ya se haya enviado.
- No se crean archivos de grabación. Si falla la transcripción, el menú permite reintentarlo o descartar el audio. Solo se conserva en memoria durante cinco minutos o hasta iniciar otro dictado. Si la sesión caduca, vuelve a iniciar sesión con ChatGPT en Codex antes de reintentar.
- El diccionario y el formato se aplican al texto recibido en este Mac. Si cambia la aplicación activa o se detecta un cambio de campo, Sermo deja el texto en el portapapeles. Al pegar automáticamente o con el atajo, puede restaurar el contenido anterior incluso tras varios pegados seguidos. Si copias algo nuevo, se respeta esa copia.
- El historial empieza desactivado. El último texto sigue disponible en memoria hasta olvidarlo, reemplazarlo o salir. Si activas el historial se guardan hasta 200 textos en `~/Library/Application Support/Sermo Codex/history.json`, en claro, durante el plazo que elijas. Reducir el plazo descarta los textos anteriores y desactivarlo borra el archivo.
- Si usas otra aplicación de dictado, elige atajos distintos para evitar que ambas respondan a la vez.

## Compilación y pruebas

Consulta los [requisitos de compilación](../README.md). Ejecuta los comandos desde la raíz de Sermo.

| Comando | Resultado |
| --- | --- |
| `make build` | Compila y verifica la firma de `build/DerivedData/Build/Products/Release/Sermo.app`. |
| `make install` | Instala en `~/Applications`. Cierra la aplicación antes de actualizarla. |
| `make test` | Verifica el audio, los atajos, el formato, la retención, la cancelación y las respuestas simuladas sin acceder a tu sesión. |
| `make test-menu` | Comprueba los indicadores de los atajos y las acciones de Ajustes y Salir en un menú aislado. |
| `make test-clipboard` | Prueba el pegado repetido y la restauración del formato con un portapapeles temporal independiente. Requiere acceso al servicio de portapapeles de macOS. |
| `make test-overlay` | Comprueba los ajustes, los anclajes y el área de los botones en los estados del panel. |
| `make test-appearance` | Comprueba las zonas del selector de posición y dibuja el editor en modo claro y oscuro en `build/Codex/Appearance` sin abrir el micrófono. |
| `make test-live` | Prueba el borrador local con una frase sintética de 48 kHz y el modelo `es_ES` instalado. |
| `make test-local` | Prueba Parakeet v3 en este Mac con una frase sintética. |
| `make test-local-correct` | Añade el corrector Qwen3.5 0.8B a la prueba local. |
| `make test-audio` | Transcribe una frase sintética con el motor seleccionado. Si eliges ChatGPT, se envía a ese servicio. |
| `make icon` | Regenera el icono y los SVG desde las siete barras definidas en [Icon.swift](Scripts/Icon.swift). |
| `make icons` | Genera los once acabados y las láminas de comparación. Crea `build/Codex/Sermo-Iconos.zip` con los PNG de 1024 × 1024. |

Los modos de diagnóstico `--preview`, `--local`, `--local-correct` y `--transcribe` aceptan un WAV mono a 16 kHz. Solo el último puede usar la red, según el motor elegido. Ninguno modifica el historial ni el portapapeles.

[SVG en color](Resources/Sermo.svg) · [SVG monocromo de la barra de menús](Resources/Assets.xcassets/SermoMenu.imageset/Sermo.svg)

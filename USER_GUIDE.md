# 🎥 Random Video Player para OBS

Este script permite reproducir **videos aleatorios desde una carpeta** en una fuente de tipo **Media Source (ffmpeg_source)** de OBS.  
Opcionalmente, puede **elegir un nuevo video cada vez que la fuente se hace visible** y/o **encadenar videos distintos cuando uno finaliza**.

---

## 📦 Requisitos
- **OBS Studio 28+**
- Fuente de tipo **Media Source** creada en tu escena (no activar "Loop" ni "Reiniciar al activar").
- Videos en formato `.mp4`, `.mov`, `.mkv`, `.webm` o `.m4v`.
- El script `random_video_player.lua`.

---

## ⚙️ Instalación
1. Abre OBS.
2. Ve a **Herramientas → Scripts**.
3. Pulsa **+** y selecciona `random_video_player.lua`.
4. En el panel de la derecha verás las opciones de configuración.

---

## 🔧 Configuración
- **Media Source objetivo** → Selecciona la fuente de tipo *Media Source* donde se reproducirán los videos.
- **Carpeta de vídeos** → Carpeta donde guardas tus videos.
- **Incluir subcarpetas** → Si está marcado, también usará videos de carpetas dentro.
- **Elegir al mostrar la fuente** →  
  - ✅ Activado: cada vez que la fuente se hace visible, se elige un **nuevo video aleatorio**.  
  - ❌ Desactivado: se repite el mismo archivo, pero siempre se **reinicia** al entrar.
- **Reemplazar al finalizar (encadenar)** →  
  - ✅ Activado: al terminar un video, si la fuente sigue visible, se elige otro distinto automáticamente.  
  - ❌ Desactivado: solo se reproduce un video.
- **Delay (ms) al mostrar** → Retardo antes de elegir/arrancar video al hacerse visible (recomendado: `300–500 ms`).
- **Delay (ms) tras finalizar** → Espera antes de poner el siguiente video (cuando está activado *encadenar*).
- **Delay (ms) de arranque** → Tiempo que el script espera tras cambiar el archivo antes de dar la orden de *PLAY*.  
  - Según tus pruebas, el mínimo estable es **120 ms**. Si ves que no arranca, prueba subirlo a `150–200 ms`.

---

## ▶️ Uso
1. Oculta la fuente de vídeo en tu escena de OBS.
2. Muestra la fuente:
   - Si activaste *Elegir al mostrar la fuente*, se cargará y reproducirá un video aleatorio.
   - Si no, se reiniciará el último video cargado.
3. Cuando el video termine:
   - Si activaste *Reemplazar al finalizar*, se cargará y reproducirá otro video aleatorio automáticamente.
   - Si no, la fuente quedará en negro.

---

## ❗ Notas importantes
- **Configura la Media Source así**:
  - `Loop` → **OFF**
  - `Reiniciar cuando esté activa` → **OFF**
  - `Cerrar archivo cuando no esté activa` → **ON**
- El script **evita bucles** automáticos (no se reinicia solo).
- Para probar, asegúrate de tener **al menos 2 videos en la carpeta** si quieres evitar repeticiones.

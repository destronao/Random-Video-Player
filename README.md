# 🎥 Random Video Player for OBS (Lua Script)

Este repositorio contiene un script en **Lua para OBS Studio (28+)** que permite reproducir **videos aleatorios desde una carpeta** en una fuente de tipo **Media Source (ffmpeg_source)**.

---

## ✨ Características principales
- 🎞️ **Reproducción aleatoria**: selecciona un video distinto cada vez que la fuente se hace visible.  
- 🔄 **Reproducción encadenada (opcional)**: al terminar un video, carga otro distinto si la fuente sigue visible.  
- 🖼️ **Compatibilidad con escenas y grupos**: detecta la visibilidad real incluso dentro de escenas anidadas.  
- ⏱️ **Delays configurables**: controla el tiempo de espera al mostrar la fuente o al encadenar videos.  
- 🛡️ **Protección anti-bucle**: evita reinicios infinitos causados por eventos internos de OBS.  
- 📂 **Soporte para carpetas y subcarpetas** con videos `.mp4`, `.mov`, `.mkv`, `.webm`, `.m4v`.  

---

## 📦 Requisitos
- OBS Studio **28 o superior**  
- Fuente **Media Source (ffmpeg_source)** en la escena (⚠️ **no usar VLC Source**)  
- Configuración recomendada en la Media Source:  
  - `Loop` → **OFF**  
  - `Reiniciar cuando esté activa` → **OFF**  
  - `Cerrar archivo cuando no esté activa` → **ON**  

---

## ⚙️ Instalación y uso rápido
1. Descarga `random_video_player.lua` desde este repositorio.  
2. Abre OBS.  
3. Ve a **Herramientas → Scripts**.  
4. Pulsa **+** y selecciona `random_video_player.lua`.  
5. En el panel de la derecha configura:  
   - Fuente objetivo (Media Source).  
   - Carpeta de vídeos.  
   - Opciones: *Elegir al mostrar*, *Encadenar al finalizar*, etc.  
6. Cambia a tu escena con la fuente → ¡se reproducirá un video aleatorio!  

---

## 📚 Documentación
El repositorio incluye dos guías:  
- [`USER_GUIDE.md`](./USER_GUIDE.md) → Guía sencilla para usuarios y streamers.  
- [`DEVELOPER_GUIDE.md`](./DEVELOPER_GUIDE.md) → Documentación técnica para quienes quieran modificar o extender el script.  

---

## 📂 Estructura
```
random_video_player/
├─ random_video_player.lua   # Script principal de OBS
├─ USER_GUIDE.md             # Guía para usuarios
├─ DEVELOPER_GUIDE.md        # Guía para desarrolladores
```

---

## 🚀 Casos de uso
- Pantalla de **pausa con clips aleatorios** de tu canal.  
- **Intro aleatoria** antes de empezar el directo.  
- **Videos divertidos o memes** entre partidas para entretener al chat.  

---

## 🛠️ Desarrollo
Si quieres entender la lógica interna o extender el script, revisa:  
👉 [`DEVELOPER_GUIDE.md`](./DEVELOPER_GUIDE.md)

---

## 📸 Nota sobre el delay mínimo
En pruebas se comprobó que el arranque más estable se consigue con **120 ms** en `Delay de arranque (start_delay_ms)`.  
Si en tu PC el video no arranca al primer intento, sube este valor a `150–200 ms`.

---

## 📜 Licencia
Este proyecto se distribuye bajo la licencia **GPL-3.0**.  
Eres libre de usarlo, modificarlo y redistribuirlo bajo los términos de la [GNU General Public License v3.0](https://www.gnu.org/licenses/gpl-3.0.html).

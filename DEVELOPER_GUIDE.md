# 🛠️ Developer Guide – Random Video Player (OBS Lua)

Este script controla una fuente `ffmpeg_source` en OBS y selecciona videos aleatorios desde una carpeta.  
Está pensado para usarse como **módulo adicional en OBS**, no como parte del servidor Flask.

---

## 📂 Estructura recomendada
```
random_video_player/
│
├─ random_video_player.lua   # Script principal de OBS
├─ USER_GUIDE.md             # Documentación para usuarios
├─ DEVELOPER_GUIDE.md        # Documentación técnica
```

---

## 🔑 Lógica principal

### Estados internos
- `is_visible` → indica si la fuente está visible en la escena activa.
- `last_path` → guarda la última ruta de video para evitar repetir.
- `changing` → flag anti-reentrancia (bloquea señales durante ~200–250 ms).
- `show_pending` → evita múltiples disparos al mostrar fuente.
- `end_pending` → evita múltiples disparos en `media_ended`.

### Flujo
1. **Visibilidad**:
   - Se capturan señales `source_show`, `source_hide`, `source_activate`, `source_deactivate` y eventos de frontend (`SCENE_CHANGED`, `TRANSITION_STOPPED`, `FINISHED_LOADING`).
   - Al hacerse visible:
     - Si `pick_on_show == true` → se llama a `choose_and_set()` (elige video nuevo).
     - Si `pick_on_show == false` → se reinicia el video actual.
   - Se aplica un delay (`delay_ms_show`) antes de ejecutar.

2. **Cambio de video** (`choose_and_set`):
   - Usa `list_files` para recoger videos válidos.
   - `pick_random_excluding` evita repetir el último.
   - `set_media_file` hace:
     - `obs_source_media_stop`
     - `obs_source_update` con nuevo archivo y flags
     - Programa `delayed_start_play` tras `start_delay_ms`.

3. **Arranque diferido** (`delayed_start_play`):
   - Reobtiene la fuente con `get_media_source()`.
   - Llama `obs_source_media_play_pause(src, false)` para iniciar la reproducción.

4. **Fin del vídeo** (`media_ended`):
   - Si `auto_next_on_end == true` y la fuente sigue visible → programa `choose_and_set()` tras `delay_ms_end`.

---

## ⚙️ Propiedades en OBS
- `source_name` → nombre de la fuente `ffmpeg_source`.
- `folder_path` → carpeta con videos.
- `include_subfolders` → boolean.
- `pick_on_show` → bool (nuevo video al hacerse visible).
- `auto_next_on_end` → bool (encadenar videos).
- `delay_ms_show` → int (retardo antes de reproducir al mostrar).
- `delay_ms_end` → int (retardo antes de poner siguiente video al terminar).
- `start_delay_ms` → int (retardo para dar PLAY tras cambiar de archivo).

---

## 🔄 Extensiones posibles
- Añadir soporte para más formatos (`extensions`).
- Guardar/cargar configuración en JSON (como en tu otro proyecto).
- Exponer API vía `obs-websocket` para control remoto.
- Implementar historial de reproducción para evitar repeticiones hasta agotar lista.

---

## 📝 Notas técnicas
- `obs_source_addref` no está disponible en Lua → se eliminó.
- Se usa `obs_source_media_play_pause(src, false)` para iniciar después del update.
- El arranque se hace con un `timer` corto (`start_delay_ms` ≈ 120–200 ms) para dar tiempo a ffmpeg a abrir el archivo.
- La visibilidad se comprueba **recursivamente** en escenas y grupos, para que funcione en cualquier jerarquía.

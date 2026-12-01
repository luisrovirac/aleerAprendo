# A leer aprendo

App Flutter para enseñar a leer a niños y niñas en español. Funciona en **Android** y **web** (también compila para Windows/iOS).

## Ejecutar

Los datos (usuarios, palabras, temas, progreso) viven en **PostgreSQL**, detrás de una API en Dart (`server/`). La app habla con esa API.

### 1. Base de datos y API

```bash
# Crea la base de datos (una vez)
createdb -U postgres a_leer_aprendo

cd server
cp .env.example .env         # edita DATABASE_URL y ADMIN_TOKEN_SECRET
dart pub get
dart run bin/server.dart     # http://localhost:8085 — crea las tablas y datos iniciales
```

### 2. App

```bash
flutter pub get
flutter run -d chrome                                         # usa http://localhost:8085
flutter run -d <android-id> --dart-define=API_URL=http://192.168.1.50:8085   # móvil real: IP del PC
flutter run --dart-define=API_URL=https://api.midominio.com   # servidor de producción
flutter run --dart-define=LOCAL_DB=true                       # arranca en modo sin conexión
flutter test                                                  # pruebas de la app
```

En el emulador de Android, `localhost` del PC es `10.0.2.2` (la app lo usa por defecto).

**Admin por defecto:** usuario `admin`, contraseña `admin123`. Cámbiala desde el panel (icono 🔑).

## Modos y sincronización (pantalla inicial)

- **En línea:** PostgreSQL a través de la API. **Sin conexión:** archivo SQLite del dispositivo (`a_leer_aprendo.db`, en la carpeta de datos de la app; en la web, el almacenamiento del navegador). La app recuerda el modo elegido.
- **Sincronizar:** copia PostgreSQL → SQLite o SQLite → PostgreSQL. No borra nada: añade lo que falta, combina el progreso y, si un perfil o palabra difiere, queda el del origen. Lo borrado o reiniciado en un solo lado vuelve al sincronizar desde el otro. Subir temas, palabras y lecciones al servidor pide la contraseña de administrador; las contraseñas no se sincronizan.

## Vocales, letras y sílabas

Cada lección: la app muestra y dice los elementos, luego pide al niño que los diga. En las sílabas, desde la segunda lección, al lograr las cinco se leen palabras formadas solo con sílabas ya vistas. Una lección se abre al completar la anterior. Tras 3 fallos aparecen los botones Bien/Mal para que valide un adulto.

El contenido está en las tablas `learn_groups` y `learn_items` (progreso en `learn_progress`), en ambas bases de datos. `packages/aleer_core/lib/learn_seed.dart` solo las rellena la primera vez.

## Modalidades

| Modalidad | Qué hace |
|---|---|
| **Sílaba a sílaba** | Resalta cada sílaba; al decirla bien suena la frase de acierto del tema y pasa a la siguiente. Si la palabra tiene más de una sílaba, al final pregunta "¿Qué dice?" y, si acierta, dice "¡Muy bien!". |
| **Palabra completa** | Muestra la palabra y el niño la lee entera. |
| **Escucha y elige** | La app dice una palabra y el niño toca la correcta entre 3. |

## Configuración por perfil (⚙️ en el menú del niño)

- **Letras:** MAYÚSCULAS (por defecto) · minúsculas · Primera mayúscula.
- **Si se equivoca:** decirle la sílaba y esperar a que la repita (por defecto) · "Vuelve a intentarlo".
- **Imagen:** después de leerla bien (por defecto) · imagen y palabra a la vez · primero la palabra y luego la imagen · sin imagen.
- **Escucha flexible:** acepta pronunciaciones aproximadas (b/v, c/k, "p" por "pe"…).
- **Botones de ayudante ✔/✘:** un adulto valida a mano. Si no hay micrófono, salen siempre.
- **¿Cómo le llamamos?:** con el trato del tema ("Alteza", "Equipo"…) o por su nombre ("Sofía, ¿qué dice?").
- **Avanzar automáticamente:** al terminar una lección se abre la siguiente; al terminar un juego se pasa a la siguiente modalidad (sílaba → palabra completa → escucha y elige → menú). Desactivado por defecto.
- **Voz:** elegir la predeterminada del sistema o alguna de las voces instaladas (las de español primero), con botón «Probar voz». Se guarda en el perfil. En Android/web el motor no informa del género: se muestra cuando se deduce del nombre de la voz. La B del abecedario se dice «be» con una voz en español.
- **Gestionar temas:** crear, editar y borrar temas desde el perfil (pide la contraseña de admin).

## Datos

- **PostgreSQL** (`server/lib/store.dart`): temas, usuarios (nombre, foto, tema, configuración), palabras (texto, sílabas, emoji o imagen, orden, activa), progreso por usuario, palabra y modalidad, y administradores. Las tablas y los datos iniciales se crean solos al arrancar el servidor si no existen.
- **API** (`server/lib/api.dart`): lectura pública; crear/editar perfiles y guardar progreso sin sesión; todo lo demás (palabras, temas, borrar usuarios, reiniciar progreso, contraseña) exige iniciar sesión de admin.
- **Código compartido** (`packages/aleer_core`): modelos, silabeo y datos iniciales, usados por la app y el servidor.
- **SQLite local** (`lib/data/database.dart`): modo sin conexión y pruebas.
- **Sincronización** (`packages/aleer_core/lib/sync.dart`): la misma lógica en la app y en el servidor.

Prueba de integración del servidor (borra las tablas, usa una BD aparte):

```bash
createdb -U postgres a_leer_aprendo_test
cd server
TEST_DATABASE_URL="postgresql://postgres:PASS@localhost:5432/a_leer_aprendo_test?sslmode=disable" dart test
```

### Desplegar en el servidor

La API va en el servidor Linux (PM2 + túnel de Cloudflare). Se compila en el PC: el servidor no necesita Dart.

**Una sola vez**, en el servidor:

```bash
sudo -u postgres createuser --pwprompt aleer
sudo -u postgres createdb -O aleer a_leer_aprendo
mkdir -p ~/projects/aleer-api && cd ~/projects/aleer-api
openssl rand -hex 32        # para ADMIN_TOKEN_SECRET
nano .env && chmod 600 .env
```

```bash
DATABASE_URL=postgresql://aleer:CLAVE@127.0.0.1:5432/a_leer_aprendo?sslmode=disable
HOST=127.0.0.1
PORT=8085
ADMIN_PASSWORD=UNA_CLAVE_LARGA
ADMIN_TOKEN_SECRET=LO_QUE_DIO_OPENSSL
CORS_ORIGIN=https://TU-SITIO.netlify.app
```

`ADMIN_PASSWORD` solo cuenta al crear la base de datos. En Cloudflare Zero Trust → Networks → Tunnels → tu túnel → Public Hostnames, añade `aleer-api.devsax.site` → `HTTP` → `127.0.0.1:8085`.

**Cada vez**, en el PC: `.\server\deploy\deploy.ps1 -Server luis@IP_DEL_SERVIDOR`. Comprueba `https://aleer-api.devsax.site/health`.

### Publicar la web en Netlify

`flutter build web --release` y sube `build/web`. En release la app usa `productionApiUrl` (`lib/config.dart`).

## Panel de administración (🔒 en la pantalla inicial)

- **Palabras:** crear, editar, borrar, activar o desactivar, y reordenar arrastrando. Las sílabas se separan solas (editables). Imagen: emoji o foto subida.
- **Usuarios:** CRUD, progreso por modalidad y reinicio del progreso.
- **Temas:** CRUD con mascota, emojis decorativos, colores, trato (cómo llama al niño) y las 4 frases (acierto, palabra correcta, fallo, "¿Qué dice?"). En las frases, `{trato}` se cambia por el trato del tema o por el nombre del niño, según su perfil.

Temas incluidos (originales, sin marcas registradas): Princesas, Cachorros al rescate, Superhéroes y Espacio.

## Android

`flutter doctor` indica que faltan las **cmdline-tools** del SDK y aceptar las licencias:

1. Android Studio → SDK Manager → SDK Tools → marca *Android SDK Command-line Tools*.
2. `flutter doctor --android-licenses`
3. Conecta el móvil con depuración USB y ejecuta `flutter run`.

El reconocimiento de voz usa el motor de Google del teléfono; conviene tener instalado el paquete de voz en español.

## Notas

- En web el micrófono funciona en **Chrome/Edge** y requiere `localhost` o HTTPS.
- Tras cambiar dependencias de web, regenera el worker de SQLite: `dart run sqflite_common_ffi_web:setup`.

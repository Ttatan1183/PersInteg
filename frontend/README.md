# PersInteg — aplicación móvil

Cliente Flutter de PersInteg, desarrollado primero para Android. La estructura
`lib/features` separa las funcionalidades de Notas, Calendario, Proyectos y
autenticación; `lib/core` contiene navegación, tema y almacenamiento compartido.

## Requisitos

- Flutter y Dart compatibles con las versiones declaradas en `pubspec.yaml`.
- Android Studio y un emulador Android o dispositivo con depuración USB.

## Configurar la API

La URL base se establece al compilar con `--dart-define=API_BASE_URL=...`; no
hay una URL de API incorporada en el código.

Para desarrollo en el emulador Android:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

En un dispositivo físico, usa una URL HTTP accesible desde ese dispositivo y
desde el backend. Para compilar release, configura el host HTTPS de producción:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com
```

No uses URLs HTTP ni hosts de desarrollo en una compilación de producción.
El tráfico HTTP está permitido solo en el manifiesto Android de depuración;
las compilaciones release mantienen la política de Android y requieren HTTPS.

## Ejecutar y validar

```powershell
flutter pub get
flutter analyze
flutter test
```

Para seleccionar un dispositivo concreto, consulta `flutter devices` y usa
`flutter run -d <device-id> --dart-define=API_BASE_URL=<api-url>`.

## Persistencia

Notas, eventos de calendario y proyectos se guardan localmente con Isar. No
borres ni recrees la base de datos de la aplicación para actualizar el código:
eso podría eliminar los datos almacenados en el dispositivo.

La integración con IA y la sincronización remota no están implementadas.

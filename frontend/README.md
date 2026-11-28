# PersInteg — aplicación móvil

Cliente Flutter de PersInteg, desarrollado primero para Android. La estructura
`lib/features` separa las funcionalidades de Notas, Calendario, Proyectos y
autenticación; `lib/core` contiene navegación, tema y almacenamiento compartido.

## Requisitos

- Flutter y Dart compatibles con las versiones declaradas en `pubspec.yaml`.
- Android Studio y un emulador Android o dispositivo con depuración USB.

## Ejecutar y validar

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Para seleccionar un dispositivo concreto, consulta `flutter devices` y usa
`flutter run -d <device-id>`.

## Persistencia

Notas, eventos de calendario y proyectos se guardan localmente con Isar. No
borres ni recrees la base de datos de la aplicación para actualizar el código:
eso podría eliminar los datos almacenados en el dispositivo.

La integración con IA y la sincronización remota no están implementadas.

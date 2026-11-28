# PersInteg

Aplicación personal de productividad para organizar notas, calendario y proyectos.
El desarrollo prioriza Android y el almacenamiento local; el backend proporciona
la base para autenticación y servicios en la nube futuros.

## Estado

En desarrollo; todavía no está preparada para una publicación pública.

### Funcionalidad disponible

- **Notas:** edición enriquecida, organización, búsqueda, dictado y adjuntos.
- **Calendario:** eventos, vistas, recurrencias, conflictos y recordatorios locales.
- **Proyectos:** proyectos, tareas, subtareas, dependencias, checklist y progreso.
- **Backend:** API NestJS con registro e inicio de sesión mediante JWT.

Los datos de notas, calendario y proyectos se guardan localmente con Isar. Finanzas,
sincronización en la nube e integraciones externas están pendientes. La IA sigue
siendo parte de la visión futura, pero **no está implementada ni hay dependencias
de proveedores de IA en el código actual**.

## Arquitectura y tecnologías

- **Frontend:** Flutter/Dart, organizado por funcionalidades en
  `frontend/lib/features`.
- **Persistencia móvil:** Isar.
- **Backend:** NestJS/TypeScript, PostgreSQL y Prisma.
- **Autenticación:** JWT.

## Desarrollo local

### Aplicación Flutter

```powershell
Set-Location .\frontend
flutter pub get
flutter test
flutter run
```

En Windows, si la ruta del repositorio contiene comas y Gradle no puede
ejecutarse, crea una unidad temporal con `subst T: "RUTA_DEL_REPOSITORIO"` y
ejecuta los comandos desde `T:\frontend`.

### Backend

Consulta [backend/README.md](backend/README.md) para configurar PostgreSQL y las
variables locales. No subas archivos `.env` ni credenciales al repositorio.

## Próximos pasos antes de publicar

- Completar Finanzas y decidir la estrategia de sincronización.
- Revisar configuración de producción, privacidad y recuperación de cuenta.
- Configurar CI, pruebas para los módulos y proceso de publicación móvil.
- Implementar IA solo cuando se priorice y se definan sus límites y proveedores.

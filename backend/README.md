# Backend de PersInteg

API NestJS para autenticación de usuarios. Actualmente expone registro e inicio
de sesión con JWT; los módulos de notas, calendario, proyectos y finanzas aún no
están respaldados por esta API.

## Requisitos

- Node.js compatible con el proyecto.
- PostgreSQL accesible desde el entorno local.

## Configuración

1. Instala dependencias con `npm ci`.
2. Copia `.env.example` como `.env`.
3. Configura `DATABASE_URL` y un `JWT_SECRET` privado en `.env`.
4. Genera el cliente y aplica las migraciones de desarrollo:

```powershell
npx prisma generate
npx prisma migrate dev
```

No uses las credenciales de desarrollo en producción y nunca subas `.env`.

## Ejecutar en desarrollo

```powershell
npm run start:dev
```

## Validar y compilar

```powershell
npm test
npm run test:e2e
npm run build
```

El servidor escucha en el puerto `3000`. Las rutas de autenticación son
`POST /auth/register` y `POST /auth/login`.

## Variables de entorno

Usa `.env.example` como plantilla. `DATABASE_URL` debe apuntar a la base
PostgreSQL correcta y `JWT_SECRET` debe ser un secreto aleatorio fuera del
control de versiones.

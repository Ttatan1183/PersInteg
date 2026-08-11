# AppPersonal
Una aplicación personal todo en uno que combine notas, calendario, gestión de proyectos y finanzas personales, diferenciada de otras apps del mercado por tener IA integrada de forma transversal (no como un chatbot aparte, sino como un asistente que conecta los 4 módulos entre sí). 


# PersInteg

Sistema personal todo-en-uno con IA integrada: notas, calendario, 
organizador de proyectos y contabilidad de gastos.

## Stack
- Frontend: Flutter (Dart) — móvil primero, web más adelante
- Backend: NestJS (Node.js/TypeScript)
- Base de datos: PostgreSQL + Prisma ORM
- Autenticación: JWT

## Arquitectura
- Frontend: Feature-first (`lib/features/<modulo>/data|domain|presentation`)
- Backend: Modular por dominio (`src/<modulo>/controller|service|dto`)
- Comunicación: REST API en JSON

## Módulos
- [ ] Notas
- [ ] Calendario
- [ ] Proyectos (Kanban)
- [ ] Finanzas
- [ ] Motor de conexiones IA

 Estado del proyecto
 En desarrollo — Fase: estructura inicial

## Cómo correr el proyecto
### Frontend


### Backend
\`\`\`
cd backend
npm install
npx prisma migrate dev
npm run start:dev
\`\`\`

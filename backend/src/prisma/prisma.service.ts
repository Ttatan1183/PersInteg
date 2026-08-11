// La conexión a la BD, envuelta para usar con inyección de dependencias

import { Injectable, OnModuleInit, OnModuleDestroy } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';
import { ConfigService } from '@nestjs/config';

@Injectable()
export class PrismaService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  constructor(private readonly configService: ConfigService) {
    // 1. Obtenemos la URL de forma segura a través del módulo de configuración
    const connectionString = configService.get<string>('DATABASE_URL');

    if (!connectionString) {
      throw new Error('DATABASE_URL no está definido en el entorno.');
    }

    // 2. Creamos el adaptador oficial que exige Prisma 7
    const adapter = new PrismaPg({ connectionString });

    // 3. Inicializamos la clase padre (PrismaClient) pasándole el adaptador
    super({ adapter });
  }

  async onModuleInit() {
    await this.$connect();
  }

  async onModuleDestroy() {
    await this.$disconnect();
  }
}

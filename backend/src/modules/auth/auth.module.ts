// el "empaquetador" del módulo. Le dice a NestJS qué controlador y servicio pertenecen a auth, y qué otros módulos necesita importar
// (por ejemplo, más adelante importará JwtModule y PrismaModule).

import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PassportModule } from '@nestjs/passport';
import { ConfigModule, ConfigService } from '@nestjs/config'; // <-- Nuevas importaciones
import { AuthService } from './auth.service';
import { AuthController } from './auth.controller';
import { JwtStrategy } from './strategies/jwt.strategy';
import { UsersModule } from '../users/users.module';

@Module({
  imports: [
    PassportModule,
    UsersModule,
    JwtModule.registerAsync({
      imports: [ConfigModule], // Importamos ConfigModule aquí
      inject: [ConfigService], // Inyectamos el servicio
      useFactory: (configService: ConfigService) => {
        // Leemos la variable de forma segura
        const jwtSecret = configService.get<string>('JWT_SECRET');

        if (!jwtSecret) {
          throw new Error('JWT_SECRET no esta definido en el entorno.');
        }

        return {
          secret: jwtSecret,
          signOptions: { expiresIn: '7d' },
        };
      },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtStrategy],
})
export class AuthModule {}

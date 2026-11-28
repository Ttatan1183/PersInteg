// Rutas: POST /auth/register, POST /auth/login
//define las rutas HTTP (endpoints). Aquí van a vivir POST /auth/register y POST /auth/login.
//El controlador NO tiene lógica de negocio — solo recibe la petición y se la pasa al service.

import { Controller, Post, Body } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import { RegisterDto } from './dto/register.dto';
import { LoginDto } from './dto/login.dto';
import { UserResponseDto } from '../users/dto/user-response.dto';

interface AuthTokenResponse {
  access_token: string;
  user: UserResponseDto;
}

@Controller('auth')
@Throttle({ default: { limit: 5, ttl: 60_000 } })
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('register')
  register(@Body() dto: RegisterDto): Promise<AuthTokenResponse> {
    return this.authService.register(dto);
  }

  @Post('login')
  login(@Body() dto: LoginDto): Promise<AuthTokenResponse> {
    return this.authService.login(dto);
  }
}

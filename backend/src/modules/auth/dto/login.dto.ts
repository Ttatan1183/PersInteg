import { IsEmail, IsString } from 'class-validator';

export class LoginDto {
  @IsEmail()
  email: string;

  @IsString()
  password: string;
}

//Estos decoradores (@IsEmail, @MinLength) hacen que NestJS rechace automáticamente cualquier request mal formado,
//antes de que tu código lo toque — es tu primera capa de seguridad.

import { Transform } from 'class-transformer';
import {
  IsEmail,
  IsString,
  MaxLength,
  MinLength,
  Validate,
} from 'class-validator';
import { MaxUtf8Bytes } from '../../../common/validators/max-utf8-bytes.validator';

export class LoginDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim().toLowerCase() : value,
  )
  @IsEmail({}, { message: 'Correo electrónico inválido.' })
  email: string;

  @IsString({ message: 'La contraseña debe ser texto.' })
  @MinLength(8, {
    message: 'La contraseña debe tener al menos 8 caracteres.',
  })
  @MaxLength(72, {
    message: 'La contraseña no puede superar los 72 caracteres.',
  })
  @Validate(MaxUtf8Bytes, [72], {
    message: 'La contraseña no puede superar los 72 bytes en UTF-8.',
  })
  password: string;
}

//Estos decoradores (@IsEmail, @MinLength) hacen que NestJS rechace automáticamente cualquier request mal formado,
//antes de que tu código lo toque — es tu primera capa de seguridad.

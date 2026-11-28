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
  @IsEmail()
  email: string;

  @IsString()
  @MinLength(8)
  @MaxLength(72)
  @Validate(MaxUtf8Bytes, [72])
  password: string;
}

//Estos decoradores (@IsEmail, @MinLength) hacen que NestJS rechace automáticamente cualquier request mal formado,
//antes de que tu código lo toque — es tu primera capa de seguridad.

import {
  ValidationArguments,
  ValidationOptions,
  ValidatorConstraint,
  ValidatorConstraintInterface,
  registerDecorator,
} from 'class-validator';

@ValidatorConstraint({ name: 'maxUtf8Bytes', async: false })
export class MaxUtf8BytesConstraint implements ValidatorConstraintInterface {
  validate(value: unknown, args: ValidationArguments): boolean {
    const [maxBytes] = args.constraints;
    return (
      typeof value === 'string' &&
      typeof maxBytes === 'number' &&
      Buffer.byteLength(value, 'utf8') <= maxBytes
    );
  }

  defaultMessage(): string {
    return 'must not exceed 72 UTF-8 bytes';
  }
}

export function MaxUtf8Bytes(
  maxBytes: number,
  validationOptions?: ValidationOptions,
): PropertyDecorator {
  return (target: object, propertyName: string | symbol) => {
    registerDecorator({
      target: target.constructor,
      propertyName:
        typeof propertyName === 'string'
          ? propertyName
          : (propertyName.description ?? ''),
      options: validationOptions,
      constraints: [maxBytes],
      validator: MaxUtf8BytesConstraint,
    });
  };
}

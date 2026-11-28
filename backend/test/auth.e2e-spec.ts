import { randomUUID } from 'node:crypto';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from './../src/app.module';
import { PrismaService } from './../src/prisma/prisma.service';

describe('Authentication and current-user routes (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let email: string;

  beforeEach(async () => {
    email = `phase0-${randomUUID()}@example.test`;
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    prisma = app.get(PrismaService);
    await app.init();
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
    await app.close();
  });

  it('registers a user and returns an access token', async () => {
    const response = await registerUser();

    expect(response.status).toBe(201);
    expect(readStringField(response.body, 'access_token')).not.toBe('');
    expect(
      readStringField(readRecordField(response.body, 'user'), 'email'),
    ).toBe(email);
  });

  it('rejects a duplicate normalized email', async () => {
    await registerUser();

    await request(app.getHttpServer())
      .post('/auth/register')
      .send({
        email: ` ${email.toUpperCase()} `,
        password: 'SecurePass123',
        name: 'Tester',
      })
      .expect(409);
  });

  it('logs in with valid credentials', async () => {
    await registerUser();

    const response = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email, password: 'SecurePass123' })
      .expect(201);

    expect(readStringField(response.body, 'access_token')).not.toBe('');
  });

  it('rejects invalid login credentials', async () => {
    await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email, password: 'WrongPass123' })
      .expect(401);
  });

  it('requires a token for GET /users/me', async () => {
    await request(app.getHttpServer()).get('/users/me').expect(401);
  });

  it('returns the authenticated user for GET /users/me', async () => {
    const response = await registerUser();
    const token = readStringField(response.body, 'access_token');

    const meResponse = await request(app.getHttpServer())
      .get('/users/me')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(readStringField(meResponse.body, 'email')).toBe(email);
  });

  it('deletes only the authenticated user account', async () => {
    const response = await registerUser();
    const token = readStringField(response.body, 'access_token');

    await request(app.getHttpServer())
      .delete('/users/me')
      .set('Authorization', `Bearer ${token}`)
      .expect(204);

    await expect(
      prisma.user.findUnique({ where: { email } }),
    ).resolves.toBeNull();
  });

  async function registerUser() {
    return request(app.getHttpServer())
      .post('/auth/register')
      .send({ email, password: 'SecurePass123', name: 'Test User' })
      .expect(201);
  }
});

function readStringField(value: unknown, fieldName: string): string {
  if (typeof value !== 'object' || value === null || !(fieldName in value)) {
    throw new Error(`Missing response field: ${fieldName}`);
  }

  const fieldValue = value[fieldName];
  if (typeof fieldValue !== 'string') {
    throw new Error(`Expected response field ${fieldName} to be a string`);
  }

  return fieldValue;
}

function readRecordField(
  value: unknown,
  fieldName: string,
): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || !(fieldName in value)) {
    throw new Error(`Missing response field: ${fieldName}`);
  }

  const fieldValue = value[fieldName];
  if (typeof fieldValue !== 'object' || fieldValue === null) {
    throw new Error(`Expected response field ${fieldName} to be an object`);
  }

  return fieldValue;
}

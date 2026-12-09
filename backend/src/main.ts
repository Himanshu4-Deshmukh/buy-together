import { ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import * as express from 'express';
import { join } from 'path';
import { AppModule } from './app.module';
import { createCorsOptions } from './cors-options';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { rawBody: true });
  const config = app.get(ConfigService);
  app.setGlobalPrefix('api/v1');
  const allowLocalhostCors =
    config.get<string>('CORS_ALLOW_LOCALHOST')?.toLowerCase() === 'true';
  app.enableCors(
    createCorsOptions(config.get<string>('FRONTEND_URL'), allowLocalhostCors),
  );
  app.use('/uploads', express.static(join(process.cwd(), 'uploads'), { dotfiles: 'deny', setHeaders: (res) => res.setHeader('X-Content-Type-Options', 'nosniff') }));
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true, forbidNonWhitelisted: true }));
  const swagger = new DocumentBuilder().setTitle('BuyTogether API').setDescription('Group buying marketplace API').setVersion('1.0.0').addBearerAuth().build();
  SwaggerModule.setup('/api/docs', app, SwaggerModule.createDocument(app, swagger), { jsonDocumentUrl: '/api/docs-json' });
  await app.listen(config.get<number>('PORT', 3000));
}
bootstrap();

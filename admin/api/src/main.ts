import 'dotenv/config';
import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { readFileSync } from 'node:fs';
import { AppModule } from './app.module';
import { FirebaseAuthAdmin } from './auth/firebase-auth-admin';
import { FirestoreStore } from './data/firestore-store';

async function bootstrap() {
  if (getApps().length === 0) {
    const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
    if (!keyPath) {
      throw new Error(
        'Set GOOGLE_APPLICATION_CREDENTIALS to your Firebase service account key (see .env.example).',
      );
    }
    initializeApp({ credential: cert(JSON.parse(readFileSync(keyPath, 'utf8'))) });
  }

  const app = await NestFactory.create(
    AppModule.register({
      store: new FirestoreStore(getFirestore()),
      auth: new FirebaseAuthAdmin(getAuth()),
    }),
  );
  app.setGlobalPrefix('api');
  app.enableCors({
    origin: (process.env.WEB_ORIGIN ?? 'http://localhost:3100').split(',').map((s) => s.trim()),
    methods: ['GET', 'POST', 'PUT', 'DELETE'],
    allowedHeaders: ['Authorization', 'Content-Type'],
  });
  const port = Number(process.env.PORT ?? 4000);
  await app.listen(port);
  console.log(`Admin API listening on http://localhost:${port}/api`);
}

bootstrap();

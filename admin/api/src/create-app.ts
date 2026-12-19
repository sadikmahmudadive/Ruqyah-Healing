import 'reflect-metadata';
import { INestApplication } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { AppModule } from './app.module';
import { FirebaseAuthAdmin } from './auth/firebase-auth-admin';
import { FirestoreStore } from './data/firestore-store';
import { initFirebase } from './firebase';

/** The configured app, not yet listening. Shared by the server and Vercel. */
export async function createApp(): Promise<INestApplication> {
  initFirebase();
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
  return app;
}

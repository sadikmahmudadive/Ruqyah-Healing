import 'dotenv/config';
import { createApp } from './create-app';

async function bootstrap() {
  const app = await createApp();
  const port = Number(process.env.PORT ?? 4000);
  await app.listen(port);
  console.log(`Admin API listening on http://localhost:${port}/api`);
}

bootstrap();

import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { ADMIN, FakeAuth, MemoryStore, SECOND } from './support';

const course = (over: Record<string, unknown> = {}) => ({
  course_id: 'tajweed-1',
  title: 'Tajweed from the start',
  price_bdt: 1200,
  category_id: 'quran',
  syllabus: [
    {
      module_id: 'm1',
      module_title: 'Basics',
      lessons: [
        { lesson_id: 'l1', title: 'Letters', video_url: 'https://x/l1.mp4', duration_seconds: 360 },
        { lesson_id: 'l2', title: 'Points', video_url: 'https://x/l2.mp4' },
      ],
    },
  ],
  quizzes: [
    {
      quiz_id: 'q1',
      title: 'Final',
      questions: [{ q_id: 'a', question: 'Q?', options: ['No', 'Yes'], correct_index: 1 }],
    },
  ],
  ...over,
});

describe('admin API', () => {
  let app: INestApplication;
  let store: MemoryStore;
  let auth: FakeAuth;
  const as = (t: string) => ({ Authorization: `Bearer ${t}` });
  const http = () => request(app.getHttpServer());

  beforeEach(async () => {
    store = new MemoryStore();
    auth = new FakeAuth();
    const mod = await Test.createTestingModule({ imports: [AppModule.register({ store, auth })] }).compile();
    app = mod.createNestApplication();
    app.setGlobalPrefix('api');
    await app.init();
  });

  afterEach(() => app.close());

  describe('access', () => {
    it('refuses a request with no token', async () => {
      await http().get('/api/stats').expect(401);
    });
    it('refuses a token that does not verify', async () => {
      await http().get('/api/stats').set(as('garbage')).expect(401);
    });
    it('refuses a signed in account that is not an admin', async () => {
      await http().get('/api/courses').set(as('plain')).expect(403);
      await http().post('/api/courses').set(as('plain')).send(course()).expect(403);
      expect(store.data.get('courses')?.size ?? 0).toBe(0);
    });
    it('serves the resource descriptions to an admin', async () => {
      const res = await http().get('/api/meta').set(as('admin')).expect(200);
      const keys = res.body.resources.map((r: { key: string }) => r.key);
      expect(keys).toEqual(
        expect.arrayContaining(['users', 'courses', 'lessons', 'therapists', 'appointments', 'orders', 'wallpapers', 'doctor-codes']),
      );
    });
    it('rejects an unknown resource', async () => {
      await http().get('/api/secrets').set(as('admin')).expect(404);
    });
  });

  describe('courses', () => {
    it('creates, reads, edits and deletes a course, and logs each change', async () => {
      const created = await http().post('/api/courses').set(as('admin')).send(course()).expect(201);
      expect(created.body.id).toBe('tajweed-1');
      expect(store.data.get('courses')?.get('tajweed-1')?.price_bdt).toBe(1200);

      await http().post('/api/courses').set(as('admin')).send(course()).expect(409);

      const edited = await http()
        .put('/api/courses/tajweed-1')
        .set(as('admin'))
        .send({ price_bdt: '999', title: ' New title ', course_id: 'hijacked', evil: 1 })
        .expect(200);
      expect(edited.body.price_bdt).toBe(999);
      expect(edited.body.title).toBe('New title');
      expect(edited.body.course_id).toBe('tajweed-1'); // the id cannot be edited
      expect(edited.body.evil).toBeUndefined();
      expect(edited.body.syllabus).toHaveLength(1); // untouched fields stay

      await http().delete('/api/courses/tajweed-1').set(as('admin')).expect(200);
      await http().get('/api/courses/tajweed-1').set(as('admin')).expect(404);

      const log = await http().get('/api/audit').set(as('admin')).expect(200);
      expect(log.body.items.map((i: { action: string }) => i.action).sort()).toEqual(['create', 'delete', 'update']);
      expect(log.body.items[0].actor_email).toBe(ADMIN.email);
    });

    it('explains what is wrong with a bad course', async () => {
      const dupLessons = course({
        syllabus: [
          {
            module_id: 'm1',
            module_title: 'A',
            lessons: [{ lesson_id: 'x', title: 'One' }],
          },
          { module_id: 'm2', module_title: 'B', lessons: [{ lesson_id: 'x', title: 'Two' }] },
        ],
      });
      const res = await http().post('/api/courses').set(as('admin')).send(dupLessons).expect(400);
      expect(res.body.errors['syllabus[1].lessons[0].lesson_id']).toMatch(/twice/);

      const badQuiz = course({
        quizzes: [
          { quiz_id: 'q', title: 'T', questions: [{ q_id: 'a', question: 'Q', options: ['Only'], correct_index: 3 }] },
        ],
      });
      const res2 = await http().post('/api/courses').set(as('admin')).send(badQuiz).expect(400);
      expect(res2.body.errors['quizzes[0].questions[0].options']).toBeDefined();
      expect(res2.body.errors['quizzes[0].questions[0].correct_index']).toBeDefined();

      const res3 = await http()
        .post('/api/courses')
        .set(as('admin'))
        .send({ title: '', price_bdt: -5, category_id: 'cooking', course_id: 'a/b' })
        .expect(400);
      expect(Object.keys(res3.body.errors)).toEqual(expect.arrayContaining(['title', 'price_bdt', 'category_id']));
      expect(store.data.get('courses')?.size ?? 0).toBe(0);
    });

    it('lists with a filter, search, sorting and paging', async () => {
      for (const [id, title, cat] of [
        ['c1', 'Beta', 'quran'],
        ['c2', 'Alpha', 'quran'],
        ['c3', 'Gamma Hijama', 'hijama'],
      ]) {
        await http().post('/api/courses').set(as('admin')).send(course({ course_id: id, title, category_id: cat })).expect(201);
      }
      const all = await http().get('/api/courses').set(as('admin')).expect(200);
      expect(all.body.items.map((i: { title: string }) => i.title)).toEqual(['Alpha', 'Beta', 'Gamma Hijama']);

      const quran = await http().get('/api/courses?category_id=quran').set(as('admin')).expect(200);
      expect(quran.body.total).toBe(2);

      const search = await http().get('/api/courses?q=hijama').set(as('admin')).expect(200);
      expect(search.body.items.map((i: { id: string }) => i.id)).toEqual(['c3']);

      const paged = await http().get('/api/courses?pageSize=2&page=2').set(as('admin')).expect(200);
      expect(paged.body.items).toHaveLength(1);
      expect(paged.body.total).toBe(3);

      // Unknown filter keys are ignored, not passed to the database.
      const odd = await http().get('/api/courses?password=x').set(as('admin')).expect(200);
      expect(odd.body.total).toBe(3);
    });

    it('lists the enrolments of a course', async () => {
      await http().post('/api/courses').set(as('admin')).send(course()).expect(201);
      store.seed('courses/tajweed-1/enrollments', 'u1', {
        paid: true,
        progress_percentage: 50,
        completed_lessons: ['l1'],
        exam_score: 80,
        quiz_attempts: 2,
      });
      const res = await http().get('/api/courses/tajweed-1/enrollments').set(as('admin')).expect(200);
      expect(res.body.items[0]).toMatchObject({ user_id: 'u1', paid: true, completed_lessons: 1, exam_score: 80, quiz_attempts: 2 });
      await http().get('/api/courses/missing/enrollments').set(as('admin')).expect(404);
    });
  });

  describe('users', () => {
    beforeEach(() => {
      store.seed('users', 'u1', {
        name: 'Aisha',
        email: 'a@example.com',
        role: 'patient',
        created_at: '2026-01-01T00:00:00.000Z',
        health_profile: { medical_history: ['secret'] },
        billing: { subscription_type: 'free' },
        fcm_token: 'tok',
      });
      auth.accounts.set('u1', { uid: 'u1', email: 'a@example.com', name: 'Aisha', disabled: false, admin: false, superAdmin: false });
      auth.accounts.set('admin1', { uid: 'admin1', email: ADMIN.email, name: 'Boss', disabled: false, admin: true, superAdmin: true });
      auth.accounts.set('admin2', { uid: 'admin2', email: SECOND.email, name: 'Second', disabled: false, admin: true, superAdmin: false });
    });

    it('never sends health data, billing or tokens', async () => {
      const list = await http().get('/api/users').set(as('admin')).expect(200);
      const one = await http().get('/api/users/u1').set(as('admin')).expect(200);
      for (const body of [list.body.items[0], one.body]) {
        expect(body.health_profile).toBeUndefined();
        expect(body.billing).toBeUndefined();
        expect(body.fcm_token).toBeUndefined();
      }
      expect(list.body.items[0]).toMatchObject({ name: 'Aisha', is_admin: false, disabled: false });
      expect(one.body).toMatchObject({ id: 'u1', is_admin: false, disabled: false });
    });

    it('changes a role but only to a real one, and leaves the health data alone', async () => {
      await http().put('/api/users/u1').set(as('admin')).send({ role: 'doctor' }).expect(200);
      expect(store.data.get('users')?.get('u1')).toMatchObject({ role: 'doctor', health_profile: { medical_history: ['secret'] } });
      await http().put('/api/users/u1').set(as('admin')).send({ role: 'admin' }).expect(400);
      await http().put('/api/users/u1').set(as('admin')).send({ email: 'x@y.z', health_profile: {} }).expect(400);
    });

    it('grants and revokes admin, but not on yourself', async () => {
      await http().post('/api/users/u1/admin').set(as('admin')).send({ admin: true }).expect(201);
      expect(auth.accounts.get('u1')?.admin).toBe(true);
      await http().post('/api/users/u1/admin').set(as('admin')).send({ admin: false }).expect(201);
      expect(auth.accounts.get('u1')?.admin).toBe(false);
      await http().post('/api/users/admin1/admin').set(as('admin')).send({ admin: false }).expect(403);
      await http().post('/api/users/u1/admin').set(as('admin')).send({ admin: 'yes' }).expect(400);
      await http().post('/api/users/nobody/admin').set(as('admin')).send({ admin: true }).expect(404);
    });

    it('lets only a super admin change who is an admin', async () => {
      await http().post('/api/users/u1/admin').set(as('second')).send({ admin: true }).expect(403);
      expect(auth.accounts.get('u1')?.admin).toBe(false);
    });

    it('protects super admins from everyone, including other admins', async () => {
      await http().post('/api/users/admin1/admin').set(as('second')).send({ admin: false }).expect(403);
      await http().post('/api/users/admin1/disabled').set(as('second')).send({ disabled: true }).expect(403);
      await http().delete('/api/users/admin1').set(as('second')).expect(403);
      expect(auth.accounts.get('admin1')).toMatchObject({ admin: true, disabled: false });
    });

    it('blocks and deletes accounts, but not your own', async () => {
      await http().post('/api/users/u1/disabled').set(as('admin')).send({ disabled: true }).expect(201);
      expect(auth.accounts.get('u1')?.disabled).toBe(true);
      await http().post('/api/users/admin1/disabled').set(as('admin')).send({ disabled: true }).expect(403);
      await http().delete('/api/users/admin1').set(as('admin')).expect(403);

      await http().delete('/api/users/u1').set(as('admin')).expect(200);
      expect(auth.deleted).toEqual(['u1']);
      expect(store.data.get('users')?.has('u1')).toBe(false);
    });
  });

  describe('admins', () => {
    beforeEach(() => {
      auth.accounts.set('admin1', { uid: 'admin1', email: ADMIN.email, name: 'Boss', disabled: false, admin: true, superAdmin: true });
      auth.accounts.set('admin2', { uid: 'admin2', email: SECOND.email, name: 'Second', disabled: false, admin: true, superAdmin: false });
      auth.accounts.set('u1', { uid: 'u1', email: 'a@example.com', name: 'Aisha', disabled: false, admin: false, superAdmin: false });
    });

    it('is closed to ordinary admins', async () => {
      await http().get('/api/admins').set(as('second')).expect(403);
      await http().post('/api/admins').set(as('second')).send({ email: 'a@example.com' }).expect(403);
      await http().delete('/api/admins/admin2').set(as('second')).expect(403);
    });

    it('lists admins, super admins first', async () => {
      const res = await http().get('/api/admins').set(as('admin')).expect(200);
      expect(res.body.items.map((a: { uid: string }) => a.uid)).toEqual(['admin1', 'admin2']);
      expect(res.body.items[0]).toMatchObject({ super_admin: true });
    });

    it('promotes an existing account by email', async () => {
      const res = await http().post('/api/admins').set(as('admin')).send({ email: ' A@Example.com ' }).expect(201);
      expect(res.body).toEqual({ uid: 'u1', created: false });
      expect(auth.accounts.get('u1')).toMatchObject({ admin: true, superAdmin: false });
      expect(auth.created).toHaveLength(0);
    });

    it('creates a new account with a profile when the email is new', async () => {
      const res = await http()
        .post('/api/admins')
        .set(as('admin'))
        .send({ email: 'New@Example.com', password: 'longenough1', name: 'Nur' })
        .expect(201);
      expect(res.body.created).toBe(true);
      expect(auth.created[0]).toEqual({ email: 'new@example.com', password: 'longenough1', displayName: 'Nur' });
      expect(auth.accounts.get(res.body.uid)).toMatchObject({ admin: true, superAdmin: false });
      expect(store.data.get('users')?.get(res.body.uid)).toMatchObject({
        email: 'new@example.com',
        name: 'Nur',
        role: 'patient',
      });
      const log = await http().get('/api/audit').set(as('admin')).expect(200);
      expect(log.body.items[0]).toMatchObject({ action: 'create-admin', target_id: res.body.uid });
    });

    it('rejects bad input', async () => {
      await http().post('/api/admins').set(as('admin')).send({ email: 'nope' }).expect(400);
      // A new email needs a password of a sensible length.
      await http().post('/api/admins').set(as('admin')).send({ email: 'new@example.com' }).expect(400);
      await http().post('/api/admins').set(as('admin')).send({ email: 'new@example.com', password: 'short' }).expect(400);
      expect(auth.created).toHaveLength(0);
      await http().post('/api/admins').set(as('admin')).send({ email: SECOND.email }).expect(409);
    });

    it('refuses to promote a blocked account', async () => {
      auth.accounts.set('u1', { ...auth.accounts.get('u1')!, disabled: true });
      await http().post('/api/admins').set(as('admin')).send({ email: 'a@example.com' }).expect(400);
      expect(auth.accounts.get('u1')?.admin).toBe(false);
    });

    it('removes an admin but not yourself, a super admin or a non-admin', async () => {
      await http().delete('/api/admins/admin1').set(as('admin')).expect(403);
      await http().delete('/api/admins/u1').set(as('admin')).expect(404);
      await http().delete('/api/admins/nobody').set(as('admin')).expect(404);
      await http().delete('/api/admins/admin2').set(as('admin')).expect(200);
      expect(auth.accounts.get('admin2')?.admin).toBe(false);
      // The account is kept, only the access goes.
      expect(auth.deleted).toEqual([]);
    });

    it('does not let one super admin remove another', async () => {
      auth.accounts.set('admin3', { uid: 'admin3', email: 'c@example.com', name: 'C', disabled: false, admin: true, superAdmin: true });
      await http().delete('/api/admins/admin3').set(as('admin')).expect(403);
      expect(auth.accounts.get('admin3')?.admin).toBe(true);
    });
  });

  describe('other collections', () => {
    it('changes only the status of an order', async () => {
      store.seed('orders', 'o1', {
        order_id: 'o1',
        patient_id: 'p',
        order_status: 'processing',
        financials: { grand_total: 500 },
        created_at: '2026-02-01T00:00:00.000Z',
      });
      await http()
        .put('/api/orders/o1')
        .set(as('admin'))
        .send({ order_status: 'shipped', financials: { grand_total: 1 }, patient_id: 'x' })
        .expect(200);
      expect(store.data.get('orders')?.get('o1')).toMatchObject({
        order_status: 'shipped',
        patient_id: 'p',
        financials: { grand_total: 500 },
      });
      await http().put('/api/orders/o1').set(as('admin')).send({ order_status: 'lost' }).expect(400);
      await http().post('/api/orders').set(as('admin')).send({}).expect(400);
      await http().delete('/api/orders/o1').set(as('admin')).expect(400);
    });

    it('confirms and cancels appointments', async () => {
      store.seed('appointments', 'a1', {
        patient_id: 'p',
        therapist_id: 't',
        therapist_name: 'Dr A',
        status: 'pending',
        scheduled_time: '2026-03-01T10:00:00.000Z',
      });
      await http().put('/api/appointments/a1').set(as('admin')).send({ status: 'confirmed', patient_id: 'z' }).expect(200);
      expect(store.data.get('appointments')?.get('a1')).toMatchObject({ status: 'confirmed', patient_id: 'p' });
      const filtered = await http().get('/api/appointments?status=cancelled').set(as('admin')).expect(200);
      expect(filtered.body.total).toBe(0);
    });

    it('adds a therapist with a nested location and weekly hours', async () => {
      const res = await http()
        .post('/api/therapists')
        .set(as('admin'))
        .send({
          therapist_id: 'dr-a',
          name: 'Dr A',
          price_per_session: 800,
          verified_status: 'verified_basic',
          specialties: ['Hijama', ' ', 'Ruqyah'],
          location: { city: 'Dhaka', latitude: 23.8, longitude: 90.4 },
          scheduling: { weekly_hours: { Mon: ['10:00 AM', ''] }, booked_slots: [] },
        })
        .expect(201);
      expect(res.body.specialties).toEqual(['Hijama', 'Ruqyah']);
      expect(res.body.scheduling.weekly_hours).toEqual({ Mon: ['10:00 AM'] });
      expect(typeof res.body.created_at).toBe('string');
      await http()
        .post('/api/therapists')
        .set(as('admin'))
        .send({ therapist_id: 'dr-b', name: 'B', price_per_session: 1, verified_status: 'pending', location: { latitude: 200 } })
        .expect(400);
    });

    it('a self-listed practitioner can be found as pending and approved', async () => {
      store.seed('therapists', 'self1', {
        therapist_id: 'self1',
        name: 'Self Listed',
        price_per_session: 900,
        verified_status: 'pending',
        rating: 0,
        total_reviews: 0,
      });
      const pending = await http().get('/api/therapists?verified_status=pending').set(as('admin')).expect(200);
      expect(pending.body.items.map((t: { id: string }) => t.id)).toEqual(['self1']);
      await http().put('/api/therapists/self1').set(as('admin')).send({ verified_status: 'verified_basic' }).expect(200);
      const after = await http().get('/api/therapists?verified_status=pending').set(as('admin')).expect(200);
      expect(after.body.total).toBe(0);
    });

    it('creates a wallpaper and checks the image address', async () => {
      await http().post('/api/wallpapers').set(as('admin')).send({ title: 'Mosque', image_url: 'not a url' }).expect(400);
      const ok = await http()
        .post('/api/wallpapers')
        .set(as('admin'))
        .send({ title: 'Mosque', image_url: 'https://x/m.jpg', active: true })
        .expect(201);
      expect(ok.body.id).toBeDefined();
    });

    it('adds a Ruqyah guide topic, keyed by its id', async () => {
      const res = await http()
        .post('/api/ruqyah-topics')
        .set(as('admin'))
        .send({
          topic_id: 'morning',
          title: 'Morning adhkar',
          refs: ['2:255', ' 113:1 ', 'Sahih Muslim 2186', ''],
          order: 10,
          published: true,
        })
        .expect(201);
      expect(res.body.id).toBe('morning');
      expect(store.data.get('ruqyah_topics')?.get('morning')?.refs).toEqual([
        '2:255',
        '113:1',
        'Sahih Muslim 2186',
      ]);
    });

    it('refuses a topic verse that is not a real verse or a dua the app has', async () => {
      const res = await http()
        .post('/api/ruqyah-topics')
        .set(as('admin'))
        .send({ topic_id: 'bad', title: 'Bad', refs: ['2:255', '115:1', '2:0', 'Sahih Muslim 9999'] })
        .expect(400);
      expect(res.body.errors.refs).toContain('115:1');
      expect(res.body.errors.refs).toContain('2:0');
      expect(res.body.errors.refs).toContain('Sahih Muslim 9999');
      expect(res.body.errors.refs).not.toContain('2:255');
    });

    it('needs at least one verse in a topic', async () => {
      await http()
        .post('/api/ruqyah-topics')
        .set(as('admin'))
        .send({ topic_id: 'empty', title: 'Empty', refs: [] })
        .expect(400);
    });

    it('revoking a practitioner code clears it from the profile', async () => {
      store.seed('users', 'dr1', { name: 'Dr', role: 'doctor', share_code: 'ABCD2345' });
      store.seed('doctor_codes', 'ABCD2345', { uid: 'dr1', name: 'Dr', role: 'doctor' });
      await http().delete('/api/doctor-codes/ABCD2345').set(as('admin')).expect(200);
      expect(store.data.get('doctor_codes')?.has('ABCD2345')).toBe(false);
      expect(store.data.get('users')?.get('dr1')?.share_code).toBe('');
      await http().post('/api/doctor-codes').set(as('admin')).send({}).expect(400);
    });
  });

  describe('stats', () => {
    it('counts documents, statuses and course sales', async () => {
      store.seed('users', 'u1', { role: 'patient' });
      store.seed('users', 'u2', { role: 'doctor' });
      store.seed('appointments', 'a1', { status: 'pending' });
      store.seed('appointments', 'a2', { status: 'cancelled' });
      store.seed('orders', 'o1', { order_status: 'shipped' });
      store.seed('courses', 'c1', { price_bdt: 1000 });
      store.seed('courses/c1/enrollments', 'u1', { paid: true });
      store.seed('courses/c1/enrollments', 'u2', { paid: false });
      const res = await http().get('/api/stats').set(as('admin')).expect(200);
      expect(res.body.totals).toMatchObject({ users: 2, appointments: 2, orders: 1, courses: 1 });
      expect(res.body.users.byRole).toMatchObject({ patient: 1, doctor: 1, raki: 0 });
      expect(res.body.appointments.byStatus).toMatchObject({ pending: 1, cancelled: 1 });
      expect(res.body.courses).toMatchObject({ enrollments: 2, paidEnrollments: 1, courseSalesBdt: 1000, simulatedPayments: true });
    });
  });
});

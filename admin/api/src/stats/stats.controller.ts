import { Controller, Get, Inject, Param, NotFoundException } from '@nestjs/common';
import { AuditService } from '../audit/audit.service';
import { DATA_STORE, DataStore } from '../data/data-store';
import { APPOINTMENT_STATUSES, ORDER_STATUSES, USER_ROLES } from '../resources/definitions';

@Controller()
export class StatsController {
  constructor(
    @Inject(DATA_STORE) private readonly store: DataStore,
    private readonly audit: AuditService,
  ) {}

  @Get('stats')
  async stats() {
    const c = (name: string, field?: string, value?: unknown) =>
      this.store.count(name, field ? { field, value } : undefined);

    const [users, courses, lessons, therapists, wallpapers, appointments, orders, codes] = await Promise.all([
      c('users'),
      c('courses'),
      c('learn_lessons'),
      c('therapists'),
      c('wallpapers'),
      c('appointments'),
      c('orders'),
      c('doctor_codes'),
    ]);

    const byRole = await countBy(USER_ROLES, (role) => c('users', 'role', role));
    const byAppointmentStatus = await countBy(APPOINTMENT_STATUSES, (s) => c('appointments', 'status', s));
    const byOrderStatus = await countBy(ORDER_STATUSES, (s) => c('orders', 'order_status', s));

    // Enrolments live under each course. Revenue is paid enrolments times the
    // course price; payment is still simulated in the app, so no money moves.
    const courseDocs = await this.store.list('courses', { limit: 500 });
    let enrollments = 0;
    let paidEnrollments = 0;
    let courseSalesBdt = 0;
    await Promise.all(
      courseDocs.map(async (course) => {
        const path = `courses/${course.id}/enrollments`;
        const [all, paid] = await Promise.all([c(path), c(path, 'paid', true)]);
        enrollments += all;
        paidEnrollments += paid;
        courseSalesBdt += paid * Number(course.data.price_bdt ?? 0);
      }),
    );

    return {
      totals: { users, courses, lessons, therapists, wallpapers, appointments, orders, practitionerCodes: codes },
      users: { byRole },
      appointments: { byStatus: byAppointmentStatus },
      orders: { byStatus: byOrderStatus },
      courses: { enrollments, paidEnrollments, courseSalesBdt, simulatedPayments: true },
    };
  }

  /** Newest activity, for the dashboard. */
  @Get('recent')
  async recent() {
    const [appointments, orders] = await Promise.all([
      this.store.list('appointments', { limit: 200 }),
      this.store.list('orders', { limit: 200 }),
    ]);
    const newest = (docs: { id: string; data: Record<string, unknown> }[], field: string) =>
      docs
        .map((d): Record<string, unknown> => ({ ...d.data, id: d.id }))
        .sort((a, b) => String(b[field] ?? '').localeCompare(String(a[field] ?? '')))
        .slice(0, 6);
    return { appointments: newest(appointments, 'created_at'), orders: newest(orders, 'created_at') };
  }

  @Get('audit')
  async auditLog() {
    return { items: await this.audit.recent(50) };
  }

  /** Enrolments of one course (read only). */
  @Get('courses/:id/enrollments')
  async enrollments(@Param('id') id: string) {
    const course = await this.store.get('courses', id);
    if (!course) throw new NotFoundException('Course not found.');
    const docs = await this.store.list(`courses/${id}/enrollments`, { limit: 500 });
    return {
      items: docs
        .map((d) => ({
          user_id: d.id,
          paid: d.data.paid === true,
          progress_percentage: d.data.progress_percentage ?? 0,
          completed_lessons: Array.isArray(d.data.completed_lessons) ? d.data.completed_lessons.length : 0,
          exam_score: d.data.exam_score ?? null,
          quiz_attempts: d.data.quiz_attempts ?? 0,
          purchased_at: d.data.purchased_at ?? null,
        }))
        .sort((a, b) => String(b.purchased_at ?? '').localeCompare(String(a.purchased_at ?? ''))),
    };
  }
}

async function countBy(keys: string[], fn: (k: string) => Promise<number>) {
  const counts = await Promise.all(keys.map(fn));
  return Object.fromEntries(keys.map((k, i) => [k, counts[i]]));
}

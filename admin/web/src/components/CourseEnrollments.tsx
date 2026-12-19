'use client';

import { api } from '@/lib/api';
import { formatDate } from '@/lib/forms';
import { ErrorBanner, Spinner, useApiData } from './ui';

interface Enrollment {
  user_id: string;
  paid: boolean;
  progress_percentage: number;
  completed_lessons: number;
  exam_score: number | null;
  quiz_attempts: number;
  purchased_at: string | null;
}

/** Who enrolled in this course and how far they are. Read only. */
export function CourseEnrollments({ courseId }: { courseId: string }) {
  const data = useApiData(() => api<{ items: Enrollment[] }>(`/courses/${encodeURIComponent(courseId)}/enrollments`), [courseId], {
    refreshMs: 30_000,
  });
  return (
    <div className="card" style={{ marginTop: 20 }}>
      <div className="card-pad" style={{ paddingBottom: 0 }}>
        <h2>Enrolments</h2>
      </div>
      {data.loading && <Spinner />}
      {data.error && (
        <div style={{ padding: 16 }}>
          <ErrorBanner message={data.error} onRetry={data.reload} />
        </div>
      )}
      {data.data && data.data.items.length === 0 && <div className="empty">Nobody has enrolled yet.</div>}
      {data.data && data.data.items.length > 0 && (
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Learner id</th>
                <th>Paid</th>
                <th>Lessons done</th>
                <th>Progress</th>
                <th>Quiz score</th>
                <th>Attempts</th>
                <th>Enrolled</th>
              </tr>
            </thead>
            <tbody>
              {data.data.items.map((e) => (
                <tr key={e.user_id}>
                  <td className="sub">{e.user_id}</td>
                  <td>
                    <span className={`badge ${e.paid ? '' : 'grey'}`}>{e.paid ? 'Paid' : 'Not paid'}</span>
                  </td>
                  <td>{e.completed_lessons}</td>
                  <td>{Math.round(e.progress_percentage)}%</td>
                  <td>{e.exam_score === null ? '–' : `${e.exam_score}%`}</td>
                  <td>{e.quiz_attempts} / 2</td>
                  <td>{formatDate(e.purchased_at)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

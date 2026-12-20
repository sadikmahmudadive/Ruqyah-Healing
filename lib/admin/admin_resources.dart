import 'package:flutter/material.dart';

enum AdminFieldType { text, multiline, integer, decimal, boolean, select, list, readOnly }

/// One editable (or shown) field of a document.
class AdminField {
  const AdminField(
    this.key,
    this.label,
    this.type, {
    this.options = const [],
    this.required = false,
    this.help,
    this.startsOn = false,
  });

  final String key;
  final String label;
  final AdminFieldType type;
  final List<String> options;
  final bool required;
  final String? help;

  /// boolean: switched on in a new document's form.
  final bool startsOn;
}

/// A collection the admin screens manage. Documents hold more than appears
/// here (a course's modules and quiz, a therapist's schedule): an edit only
/// writes the fields listed, so the rest is never touched. The web dashboard
/// edits those nested parts.
class AdminResource {
  const AdminResource({
    required this.key,
    required this.label,
    required this.singular,
    required this.icon,
    required this.collection,
    required this.titleKey,
    required this.fields,
    this.subtitleKeys = const [],
    this.canCreate = false,
    this.canDelete = false,
    this.createdAtKey,
    this.sortKey,
    this.sortDescending = false,
    this.note,
  });

  final String key;
  final String label;
  final String singular;
  final IconData icon;
  final String collection;
  final String titleKey;
  final List<String> subtitleKeys;
  final List<AdminField> fields;
  final bool canCreate;
  final bool canDelete;

  /// Set to an ISO date when a document is created.
  final String? createdAtKey;
  final String? sortKey;
  final bool sortDescending;

  /// Shown above the list, for what this screen cannot do.
  final String? note;
}

const _categories = [
  'quran',
  'hadis',
  'sirat',
  'ruqyah',
  'hijama',
  'acupuncture',
  'acupressure',
  'homeopathy',
  'naturopathy',
  'pathology',
];

const kUserRoles = [
  'patient',
  'raki',
  'therapist',
  'doctor',
  'hakim',
  'physiotherapist',
  'psychiatrist',
];

const kAppointmentStatuses = [
  'pending',
  'pending_payment',
  'scheduled',
  'confirmed',
  'completed',
  'cancelled',
];

const kOrderStatuses = [
  'pending_payment',
  'processing',
  'shipped',
  'delivered',
  'cancelled',
];

const List<AdminResource> kAdminResources = [
  AdminResource(
    key: 'users',
    label: 'Users',
    singular: 'user',
    icon: Icons.people_alt_outlined,
    collection: 'users',
    titleKey: 'name',
    subtitleKeys: ['email', 'role'],
    sortKey: 'created_at',
    sortDescending: true,
    note:
        'Health details are not shown. Make someone an admin, block or '
        'delete an account from the web dashboard.',
    fields: [
      AdminField('name', 'Name', AdminFieldType.text),
      AdminField('email', 'Email', AdminFieldType.readOnly),
      AdminField('phone', 'Phone', AdminFieldType.text),
      AdminField(
        'role',
        'Role',
        AdminFieldType.select,
        options: kUserRoles,
        required: true,
      ),
    ],
  ),
  AdminResource(
    key: 'courses',
    label: 'Courses',
    singular: 'course',
    icon: Icons.school_outlined,
    collection: 'courses',
    titleKey: 'title',
    subtitleKeys: ['category_id', 'price_bdt'],
    sortKey: 'title',
    canDelete: true,
    note:
        'Add a course, or edit its modules, lessons and quiz, on the web '
        'dashboard.',
    fields: [
      AdminField('title', 'Title', AdminFieldType.text, required: true),
      AdminField('description', 'Description', AdminFieldType.multiline),
      AdminField(
        'price_bdt',
        'Price (BDT)',
        AdminFieldType.decimal,
        required: true,
      ),
      AdminField(
        'category_id',
        'Category',
        AdminFieldType.select,
        options: _categories,
      ),
      AdminField('level', 'Level', AdminFieldType.text),
      AdminField('instructor_name', 'Instructor', AdminFieldType.text),
      AdminField(
        'instructor_verified',
        'Instructor verified',
        AdminFieldType.boolean,
      ),
      AdminField('thumbnail_url', 'Thumbnail URL', AdminFieldType.text),
      AdminField(
        'preview_video_url',
        'Preview video URL',
        AdminFieldType.text,
        help: 'Plays for 10 seconds before the unlock card.',
      ),
    ],
  ),
  AdminResource(
    key: 'lessons',
    label: 'Learn lessons',
    singular: 'lesson',
    icon: Icons.play_lesson_outlined,
    collection: 'learn_lessons',
    titleKey: 'title',
    subtitleKeys: ['category_id', 'kind'],
    sortKey: 'order',
    canCreate: true,
    canDelete: true,
    fields: [
      AdminField('title', 'Title', AdminFieldType.text, required: true),
      AdminField(
        'category_id',
        'Category',
        AdminFieldType.select,
        options: _categories,
        required: true,
      ),
      AdminField(
        'kind',
        'Kind',
        AdminFieldType.select,
        options: ['video', 'article'],
        required: true,
      ),
      AdminField('video_url', 'Video URL', AdminFieldType.text),
      AdminField('body', 'Article text', AdminFieldType.multiline),
      AdminField('duration_minutes', 'Duration (minutes)', AdminFieldType.integer),
      AdminField('thumbnail_url', 'Thumbnail URL', AdminFieldType.text),
      AdminField(
        'order',
        'Order',
        AdminFieldType.integer,
        help: 'Smaller numbers come first.',
      ),
    ],
  ),
  AdminResource(
    key: 'ruqyah_topics',
    label: 'Ruqyah guide',
    singular: 'topic',
    icon: Icons.menu_book_outlined,
    collection: 'ruqyah_topics',
    titleKey: 'title',
    subtitleKeys: ['arabic_title'],
    sortKey: 'order',
    canCreate: true,
    canDelete: true,
    note:
        'These are added to the Daily Ruqyah Guide\'s built-in topics. To '
        'change or hide a built-in topic, use the web dashboard with that '
        'topic\'s id.',
    fields: [
      AdminField('title', 'Title', AdminFieldType.text, required: true),
      AdminField('arabic_title', 'Arabic title', AdminFieldType.text),
      AdminField('summary', 'Summary', AdminFieldType.multiline),
      AdminField(
        'refs',
        'Verses and duas',
        AdminFieldType.list,
        required: true,
        help:
            'One per line, in reading order: a verse as surah:ayah (2:255), '
            'or a dua by its hadith reference (Sahih Muslim 2186). The app '
            'skips any it cannot open.',
      ),
      AdminField(
        'order',
        'Order',
        AdminFieldType.integer,
        help: 'Built-in topics sit at 10, 20, 30… Smaller numbers come first.',
      ),
      AdminField(
        'published',
        'Shown in the app',
        AdminFieldType.boolean,
        startsOn: true,
      ),
    ],
  ),
  AdminResource(
    key: 'therapists',
    label: 'Therapists',
    singular: 'therapist',
    icon: Icons.medical_services_outlined,
    collection: 'therapists',
    titleKey: 'name',
    subtitleKeys: ['verified_status', 'price_per_session'],
    sortKey: 'name',
    canDelete: true,
    note:
        'Add a therapist, or edit their location and weekly hours, on the '
        'web dashboard.',
    fields: [
      AdminField('name', 'Name', AdminFieldType.text, required: true),
      AdminField('profile_image_url', 'Photo URL', AdminFieldType.text),
      AdminField(
        'specialties',
        'Specialties',
        AdminFieldType.list,
        help: 'One per line.',
      ),
      AdminField('experience_years', 'Years of experience', AdminFieldType.integer),
      AdminField(
        'verified_status',
        'Verification',
        AdminFieldType.select,
        options: ['pending', 'verified_basic', 'verified_gold'],
        required: true,
      ),
      AdminField('rating', 'Rating', AdminFieldType.decimal),
      AdminField(
        'price_per_session',
        'Price per session (BDT)',
        AdminFieldType.decimal,
        required: true,
      ),
    ],
  ),
  AdminResource(
    key: 'appointments',
    label: 'Appointments',
    singular: 'appointment',
    icon: Icons.event_available_outlined,
    collection: 'appointments',
    titleKey: 'therapist_name',
    subtitleKeys: ['status', 'scheduled_time'],
    sortKey: 'scheduled_time',
    sortDescending: true,
    canDelete: true,
    fields: [
      AdminField('therapist_name', 'Therapist', AdminFieldType.readOnly),
      AdminField('patient_id', 'Patient id', AdminFieldType.readOnly),
      AdminField('scheduled_time', 'Scheduled', AdminFieldType.readOnly),
      AdminField('therapy_type', 'Therapy type', AdminFieldType.text),
      AdminField(
        'status',
        'Status',
        AdminFieldType.select,
        options: kAppointmentStatuses,
        required: true,
      ),
      AdminField('fee', 'Fee (BDT)', AdminFieldType.decimal),
    ],
  ),
  AdminResource(
    key: 'orders',
    label: 'Orders',
    singular: 'order',
    icon: Icons.shopping_bag_outlined,
    collection: 'orders',
    titleKey: 'order_id',
    subtitleKeys: ['order_status', 'created_at'],
    sortKey: 'created_at',
    sortDescending: true,
    fields: [
      AdminField('order_id', 'Order id', AdminFieldType.readOnly),
      AdminField('patient_id', 'Patient id', AdminFieldType.readOnly),
      AdminField('created_at', 'Placed', AdminFieldType.readOnly),
      AdminField(
        'order_status',
        'Status',
        AdminFieldType.select,
        options: kOrderStatuses,
        required: true,
      ),
    ],
  ),
  AdminResource(
    key: 'wallpapers',
    label: 'Wallpapers',
    singular: 'wallpaper',
    icon: Icons.wallpaper_outlined,
    collection: 'wallpapers',
    titleKey: 'title',
    subtitleKeys: ['category'],
    sortKey: 'created_at',
    sortDescending: true,
    canCreate: true,
    canDelete: true,
    createdAtKey: 'created_at',
    fields: [
      AdminField('title', 'Title', AdminFieldType.text, required: true),
      AdminField('image_url', 'Image URL', AdminFieldType.text, required: true),
      AdminField('thumb_url', 'Thumbnail URL', AdminFieldType.text),
      AdminField('category', 'Category', AdminFieldType.text),
      AdminField(
        'active',
        'Visible in the app',
        AdminFieldType.boolean,
        startsOn: true,
      ),
    ],
  ),
  AdminResource(
    key: 'doctor_codes',
    label: 'Practitioner codes',
    singular: 'code',
    icon: Icons.vpn_key_outlined,
    collection: 'doctor_codes',
    titleKey: 'name',
    subtitleKeys: ['role'],
    sortKey: 'name',
    canDelete: true,
    note:
        'Deleting a code stops patients using it. The practitioner gets a '
        'new code next time they open sharing.',
    fields: [
      AdminField('name', 'Name', AdminFieldType.readOnly),
      AdminField('role', 'Role', AdminFieldType.readOnly),
      AdminField('uid', 'Account id', AdminFieldType.readOnly),
    ],
  ),
];

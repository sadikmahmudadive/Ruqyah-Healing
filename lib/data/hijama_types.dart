import 'package:flutter/material.dart';

/// Every kind of cupping the app lists, in each of the app's languages.
/// The descriptions say how each is done; they make no medical claims.
class HijamaType {
  /// The symbol inside this type's logo.
  final IconData icon;

  /// Language code to (name, description).
  final Map<String, (String, String)> text;

  const HijamaType(this.icon, this.text);

  String name(String language) => (text[language] ?? text['en']!).$1;
  String description(String language) => (text[language] ?? text['en']!).$2;
}

const kHijamaTypes = [
  HijamaType(Icons.format_color_reset_rounded, {
    'en': ('Dry Cupping', 'Cups draw up the skin by suction, with no cuts.'),
    'bn': ('ড্রাই কাপিং', 'কোনো কাটা ছাড়াই কাপ টান দিয়ে ত্বক ওপরে তোলে।'),
    'ar': ('الحجامة الجافة', 'تشفط الكؤوس الجلد دون أي تشريط.'),
    'ur': ('ڈرائی کپنگ', 'کپ بغیر کسی کٹ کے کھنچاؤ سے جلد کو اوپر اٹھاتے ہیں۔'),
    'id': ('Bekam Kering', 'Cangkir mengisap kulit tanpa sayatan.'),
  }),
  HijamaType(Icons.water_drop_rounded, {
    'en': ('Wet Cupping', 'Suction with small skin incisions to draw out a little blood.'),
    'bn': ('ওয়েট কাপিং', 'ত্বকে ছোট আঁচড় দিয়ে টানের মাধ্যমে অল্প রক্ত বের করা হয়।'),
    'ar': ('الحجامة الرطبة', 'شفط مع تشريط خفيف للجلد لإخراج قليل من الدم.'),
    'ur': ('ویٹ کپنگ', 'جلد پر ہلکے چیرے لگا کر کھنچاؤ سے تھوڑا خون نکالا جاتا ہے۔'),
    'id': ('Bekam Basah', 'Isapan disertai sayatan kecil untuk mengeluarkan sedikit darah.'),
  }),
  HijamaType(Icons.local_fire_department_rounded, {
    'en': ('Fire Cupping', 'A brief flame warms the air in a glass cup to create suction.'),
    'bn': ('ফায়ার কাপিং', 'কাচের কাপের ভেতরের বাতাস আগুনে গরম করে টান তৈরি করা হয়।'),
    'ar': ('الحجامة النارية', 'يُسخَّن الهواء داخل الكأس الزجاجية بلهب سريع لتوليد الشفط.'),
    'ur': ('فائر کپنگ', 'شیشے کے کپ کی ہوا کو لمحہ بھر شعلے سے گرم کر کے کھنچاؤ پیدا کیا جاتا ہے۔'),
    'id': ('Bekam Api', 'Nyala api singkat memanaskan udara dalam cangkir kaca untuk membuat isapan.'),
  }),
  HijamaType(Icons.swap_horiz_rounded, {
    'en': ('Moving Cupping', 'Oiled skin lets the cups glide while suction holds.'),
    'bn': ('মুভিং কাপিং', 'ত্বকে তেল মেখে টান বজায় রেখে কাপ সরানো হয়।'),
    'ar': ('الحجامة المتحركة', 'تُحرَّك الكؤوس على جلد مدهون بالزيت مع بقاء الشفط.'),
    'ur': ('موونگ کپنگ', 'تیل لگی جلد پر کھنچاؤ برقرار رکھتے ہوئے کپ پھیرے جاتے ہیں۔'),
    'id': ('Bekam Geser', 'Cangkir digeser di atas kulit berminyak sambil tetap mengisap.'),
  }),
  HijamaType(Icons.bolt_rounded, {
    'en': ('Flash Cupping', 'Cups are applied and released quickly, again and again.'),
    'bn': ('ফ্ল্যাশ কাপিং', 'কাপ দ্রুত বারবার লাগানো ও খোলা হয়।'),
    'ar': ('الحجامة الخاطفة', 'توضع الكؤوس وتُنزع بسرعة مرارًا.'),
    'ur': ('فلیش کپنگ', 'کپ بار بار تیزی سے لگائے اور ہٹائے جاتے ہیں۔'),
    'id': ('Bekam Kilat', 'Cangkir dipasang dan dilepas dengan cepat berulang kali.'),
  }),
  HijamaType(Icons.push_pin_rounded, {
    'en': ('Stationary Cupping', 'Cups stay in one place for several minutes.'),
    'bn': ('স্টেশনারি কাপিং', 'কাপ কয়েক মিনিট এক জায়গায় রাখা হয়।'),
    'ar': ('الحجامة الثابتة', 'تبقى الكؤوس في موضع واحد عدة دقائق.'),
    'ur': ('اسٹیشنری کپنگ', 'کپ چند منٹ ایک ہی جگہ رکھے جاتے ہیں۔'),
    'id': ('Bekam Diam', 'Cangkir dibiarkan di satu titik selama beberapa menit.'),
  }),
  HijamaType(Icons.monitor_heart_outlined, {
    'en': ('Pulsating Cupping', 'A pump makes the suction rise and fall in a rhythm.'),
    'bn': ('পালসেটিং কাপিং', 'পাম্পের সাহায্যে টান ছন্দে ছন্দে বাড়ে ও কমে।'),
    'ar': ('الحجامة النبضية', 'تجعل المضخة الشفط يرتفع وينخفض بإيقاع منتظم.'),
    'ur': ('پلسیٹنگ کپنگ', 'پمپ کی مدد سے کھنچاؤ ایک ترتیب سے بڑھتا اور گھٹتا ہے۔'),
    'id': ('Bekam Denyut', 'Pompa membuat isapan naik turun secara berirama.'),
  }),
  HijamaType(Icons.vaccines_rounded, {
    'en': ('Needle Cupping', 'A cup is placed over an inserted acupuncture needle.'),
    'bn': ('নিডল কাপিং', 'ফোটানো আকুপাংচার সুচের ওপর কাপ বসানো হয়।'),
    'ar': ('الحجامة بالإبر', 'توضع الكأس فوق إبرة وخز مغروسة.'),
    'ur': ('نیڈل کپنگ', 'لگی ہوئی آکوپنکچر سوئی کے اوپر کپ رکھا جاتا ہے۔'),
    'id': ('Bekam Jarum', 'Cangkir dipasang di atas jarum akupunktur yang sudah ditusukkan.'),
  }),
  HijamaType(Icons.eco_rounded, {
    'en': ('Herbal Cupping', 'Cups or skin are prepared with herbal liquids or oils.'),
    'bn': ('হারবাল কাপিং', 'ভেষজ নির্যাস বা তেল দিয়ে কাপ বা ত্বক প্রস্তুত করা হয়।'),
    'ar': ('الحجامة بالأعشاب', 'تُجهَّز الكؤوس أو الجلد بسوائل أو زيوت عشبية.'),
    'ur': ('ہربل کپنگ', 'کپ یا جلد کو جڑی بوٹیوں کے عرق یا تیل سے تیار کیا جاتا ہے۔'),
    'id': ('Bekam Herbal', 'Cangkir atau kulit diberi cairan atau minyak herbal.'),
  }),
  HijamaType(Icons.waves_rounded, {
    'en': ('Water Cupping', 'The cup is partly filled with warm water before it is applied.'),
    'bn': ('ওয়াটার কাপিং', 'লাগানোর আগে কাপে কিছুটা কুসুম গরম পানি নেওয়া হয়।'),
    'ar': ('الحجامة المائية', 'تُملأ الكأس جزئيًا بماء دافئ قبل وضعها.'),
    'ur': ('واٹر کپنگ', 'لگانے سے پہلے کپ میں کچھ نیم گرم پانی بھرا جاتا ہے۔'),
    'id': ('Bekam Air', 'Cangkir diisi sebagian air hangat sebelum dipasang.'),
  }),
  HijamaType(Icons.sensors_rounded, {
    'en': ('Magnetic Cupping', 'Cups with small magnets set inside them.'),
    'bn': ('ম্যাগনেটিক কাপিং', 'ভেতরে ছোট চুম্বক বসানো কাপ ব্যবহার করা হয়।'),
    'ar': ('الحجامة المغناطيسية', 'كؤوس بداخلها مغناطيسات صغيرة.'),
    'ur': ('میگنیٹک کپنگ', 'ایسے کپ جن کے اندر چھوٹے مقناطیس لگے ہوتے ہیں۔'),
    'id': ('Bekam Magnet', 'Cangkir dengan magnet kecil di dalamnya.'),
  }),
  HijamaType(Icons.electrical_services_rounded, {
    'en': ('Electric Cupping', 'An electric device creates and controls the suction.'),
    'bn': ('ইলেকট্রিক কাপিং', 'বৈদ্যুতিক যন্ত্র টান তৈরি ও নিয়ন্ত্রণ করে।'),
    'ar': ('الحجامة الكهربائية', 'جهاز كهربائي يولّد الشفط ويتحكم فيه.'),
    'ur': ('الیکٹرک کپنگ', 'بجلی کا آلہ کھنچاؤ پیدا اور قابو کرتا ہے۔'),
    'id': ('Bekam Elektrik', 'Alat listrik membuat dan mengatur isapan.'),
  }),
  HijamaType(Icons.spa_rounded, {
    'en': ('Massage Cupping', 'Cups are used as massage tools over oiled skin.'),
    'bn': ('ম্যাসাজ কাপিং', 'তেল মাখা ত্বকে কাপ দিয়ে মালিশ করা হয়।'),
    'ar': ('حجامة التدليك', 'تُستخدم الكؤوس أداةً للتدليك على جلد مدهون بالزيت.'),
    'ur': ('مساج کپنگ', 'تیل لگی جلد پر کپ سے مالش کی جاتی ہے۔'),
    'id': ('Bekam Pijat', 'Cangkir dipakai sebagai alat pijat di atas kulit berminyak.'),
  }),
  HijamaType(Icons.compress_rounded, {
    'en': ('Vacuum Cupping', 'A hand pump draws air out of the cup.'),
    'bn': ('ভ্যাকুয়াম কাপিং', 'হাতে চালানো পাম্প দিয়ে কাপের বাতাস বের করা হয়।'),
    'ar': ('الحجامة بالتفريغ', 'مضخة يدوية تسحب الهواء من الكأس.'),
    'ur': ('ویکیوم کپنگ', 'ہاتھ کے پمپ سے کپ کی ہوا نکالی جاتی ہے۔'),
    'id': ('Bekam Vakum', 'Pompa tangan menyedot udara dari cangkir.'),
  }),
  HijamaType(Icons.speed_rounded, {
    'en': ('Pneumatic Cupping', 'Air-pressure equipment sets the level of suction.'),
    'bn': ('নিউম্যাটিক কাপিং', 'বায়ুচাপের যন্ত্র দিয়ে টানের মাত্রা ঠিক করা হয়।'),
    'ar': ('الحجامة الهوائية', 'معدات ضغط الهواء تضبط مقدار الشفط.'),
    'ur': ('نیومیٹک کپنگ', 'ہوا کے دباؤ والا آلہ کھنچاؤ کی سطح مقرر کرتا ہے۔'),
    'id': ('Bekam Pneumatik', 'Peralatan bertekanan udara mengatur kekuatan isapan.'),
  }),
  HijamaType(Icons.face_rounded, {
    'en': ('Facial Cupping', 'Small cups with gentle suction, moved over the face.'),
    'bn': ('ফেসিয়াল কাপিং', 'ছোট কাপ দিয়ে হালকা টানে মুখে সরানো হয়।'),
    'ar': ('حجامة الوجه', 'كؤوس صغيرة بشفط لطيف تُمرَّر على الوجه.'),
    'ur': ('فیشل کپنگ', 'چھوٹے کپ ہلکے کھنچاؤ کے ساتھ چہرے پر پھیرے جاتے ہیں۔'),
    'id': ('Bekam Wajah', 'Cangkir kecil berisapan lembut digerakkan di wajah.'),
  }),
  HijamaType(Icons.auto_awesome_rounded, {
    'en': ('Cosmetic Cupping', 'Light cupping aimed at the look of the skin.'),
    'bn': ('কসমেটিক কাপিং', 'ত্বকের সৌন্দর্যের জন্য হালকা কাপিং।'),
    'ar': ('الحجامة التجميلية', 'حجامة خفيفة تُعنى بمظهر البشرة.'),
    'ur': ('کاسمیٹک کپنگ', 'جلد کی ظاہری خوبصورتی کے لیے ہلکی کپنگ۔'),
    'id': ('Bekam Kosmetik', 'Bekam ringan untuk penampilan kulit.'),
  }),
  HijamaType(Icons.contrast_rounded, {
    'en': ('Contrast Cupping', 'Alternates warm and cool cups.'),
    'bn': ('কনট্রাস্ট কাপিং', 'পালা করে গরম ও ঠান্ডা কাপ ব্যবহার করা হয়।'),
    'ar': ('الحجامة المتباينة', 'تتناوب فيها الكؤوس الدافئة والباردة.'),
    'ur': ('کنٹراسٹ کپنگ', 'باری باری گرم اور ٹھنڈے کپ استعمال کیے جاتے ہیں۔'),
    'id': ('Bekam Kontras', 'Bergantian memakai cangkir hangat dan dingin.'),
  }),
  HijamaType(Icons.bubble_chart_rounded, {
    'en': ('Silicone Cupping', 'Soft silicone cups, squeezed by hand to create suction.'),
    'bn': ('সিলিকন কাপিং', 'নরম সিলিকনের কাপ হাতে চেপে টান তৈরি করা হয়।'),
    'ar': ('حجامة السيليكون', 'كؤوس سيليكون لينة تُضغط باليد لتوليد الشفط.'),
    'ur': ('سلیکون کپنگ', 'نرم سلیکون کپ ہاتھ سے دبا کر کھنچاؤ پیدا کیا جاتا ہے۔'),
    'id': ('Bekam Silikon', 'Cangkir silikon lunak diremas dengan tangan untuk membuat isapan.'),
  }),
  HijamaType(Icons.grass_rounded, {
    'en': ('Bamboo Cupping', 'Traditional cups made from bamboo, often warmed.'),
    'bn': ('ব্যাম্বু কাপিং', 'বাঁশের তৈরি ঐতিহ্যবাহী কাপ, প্রায়ই গরম করে নেওয়া হয়।'),
    'ar': ('حجامة الخيزران', 'كؤوس تقليدية من الخيزران، وغالبًا ما تُدفّأ.'),
    'ur': ('بیمبو کپنگ', 'بانس کے بنے روایتی کپ، جو اکثر گرم کیے جاتے ہیں۔'),
    'id': ('Bekam Bambu', 'Cangkir tradisional dari bambu, sering dihangatkan.'),
  }),
  HijamaType(Icons.wine_bar_rounded, {
    'en': ('Glass Cupping', 'Clear glass cups that let the therapist watch the skin.'),
    'bn': ('গ্লাস কাপিং', 'স্বচ্ছ কাচের কাপ, যাতে থেরাপিস্ট ত্বক দেখতে পারেন।'),
    'ar': ('الحجامة الزجاجية', 'كؤوس زجاجية شفافة تتيح للمعالج مراقبة الجلد.'),
    'ur': ('گلاس کپنگ', 'شفاف شیشے کے کپ جن سے معالج جلد دیکھ سکتا ہے۔'),
    'id': ('Bekam Kaca', 'Cangkir kaca bening agar terapis dapat memantau kulit.'),
  }),
  HijamaType(Icons.recycling_rounded, {
    'en': ('Plastic Cupping', 'Light plastic cups, usually used with a hand pump.'),
    'bn': ('প্লাস্টিক কাপিং', 'হালকা প্লাস্টিকের কাপ, সাধারণত হাতের পাম্পসহ।'),
    'ar': ('الحجامة البلاستيكية', 'كؤوس بلاستيكية خفيفة تُستخدم عادةً مع مضخة يدوية.'),
    'ur': ('پلاسٹک کپنگ', 'ہلکے پلاسٹک کے کپ، عموماً ہاتھ کے پمپ کے ساتھ۔'),
    'id': ('Bekam Plastik', 'Cangkir plastik ringan, biasanya dengan pompa tangan.'),
  }),
  HijamaType(Icons.gesture_rounded, {
    'en': ('Rubber Cupping', 'Flexible rubber cups that fit curved areas.'),
    'bn': ('রাবার কাপিং', 'নমনীয় রাবারের কাপ, যা বাঁকানো অংশে বসে যায়।'),
    'ar': ('الحجامة المطاطية', 'كؤوس مطاطية مرنة تلائم المناطق المنحنية.'),
    'ur': ('ربڑ کپنگ', 'لچکدار ربڑ کے کپ جو خم دار حصوں پر ٹھیک بیٹھتے ہیں۔'),
    'id': ('Bekam Karet', 'Cangkir karet lentur yang pas di area melengkung.'),
  }),
  HijamaType(Icons.back_hand_rounded, {
    'en': ('Dry Massage Cupping', 'Gliding cups without any incisions, for a massage effect.'),
    'bn': ('ড্রাই ম্যাসাজ কাপিং', 'কোনো কাটা ছাড়াই কাপ সরিয়ে মালিশের মতো করা হয়।'),
    'ar': ('حجامة التدليك الجافة', 'كؤوس منزلقة دون تشريط لإحداث أثر التدليك.'),
    'ur': ('ڈرائی مساج کپنگ', 'بغیر کسی کٹ کے کپ پھیر کر مالش جیسا اثر دیا جاتا ہے۔'),
    'id': ('Bekam Pijat Kering', 'Cangkir digeser tanpa sayatan untuk efek pijat.'),
  }),
  HijamaType(Icons.signal_cellular_alt_1_bar_rounded, {
    'en': ('Light Cupping', 'Gentle suction, often chosen for a first session.'),
    'bn': ('লাইট কাপিং', 'মৃদু টান, প্রথমবারের জন্য প্রায়ই বেছে নেওয়া হয়।'),
    'ar': ('الحجامة الخفيفة', 'شفط لطيف يُختار غالبًا للجلسة الأولى.'),
    'ur': ('لائٹ کپنگ', 'نرم کھنچاؤ، جو اکثر پہلے سیشن کے لیے چنا جاتا ہے۔'),
    'id': ('Bekam Ringan', 'Isapan lembut, sering dipilih untuk sesi pertama.'),
  }),
  HijamaType(Icons.signal_cellular_alt_2_bar_rounded, {
    'en': ('Medium Cupping', 'Moderate suction, between light and strong.'),
    'bn': ('মিডিয়াম কাপিং', 'হালকা ও জোরালোর মাঝামাঝি টান।'),
    'ar': ('الحجامة المتوسطة', 'شفط معتدل بين الخفيف والقوي.'),
    'ur': ('میڈیم کپنگ', 'ہلکے اور تیز کے درمیان معتدل کھنچاؤ۔'),
    'id': ('Bekam Sedang', 'Isapan sedang, di antara ringan dan kuat.'),
  }),
  HijamaType(Icons.signal_cellular_alt_rounded, {
    'en': ('Strong Cupping', 'Firm suction that usually leaves darker marks.'),
    'bn': ('স্ট্রং কাপিং', 'জোরালো টান, সাধারণত গাঢ় দাগ রেখে যায়।'),
    'ar': ('الحجامة القوية', 'شفط شديد يترك عادةً آثارًا داكنة.'),
    'ur': ('اسٹرانگ کپنگ', 'تیز کھنچاؤ جو عموماً گہرے نشان چھوڑتا ہے۔'),
    'id': ('Bekam Kuat', 'Isapan kuat yang biasanya meninggalkan bekas lebih gelap.'),
  }),
  HijamaType(Icons.cloud_rounded, {
    'en': ('Ozone Cupping', 'Cupping combined with ozone gas on the skin.'),
    'bn': ('ওজোন কাপিং', 'ত্বকে ওজোন গ্যাস প্রয়োগের সঙ্গে কাপিং।'),
    'ar': ('الحجامة بالأوزون', 'حجامة مع تطبيق غاز الأوزون على الجلد.'),
    'ur': ('اوزون کپنگ', 'جلد پر اوزون گیس کے ساتھ کی جانے والی کپنگ۔'),
    'id': ('Bekam Ozon', 'Bekam yang dipadukan dengan gas ozon pada kulit.'),
  }),
  HijamaType(Icons.fireplace_rounded, {
    'en': ('Moxa Cupping', 'Cupping combined with the warmth of burning mugwort.'),
    'bn': ('মোক্সা কাপিং', 'পোড়া মাগওয়ার্ট পাতার উষ্ণতার সঙ্গে কাপিং।'),
    'ar': ('حجامة الموكسا', 'حجامة مع دفء نبات الشيح المحترق.'),
    'ur': ('موکسا کپنگ', 'جلتی ہوئی ناگ دونا بوٹی کی حرارت کے ساتھ کپنگ۔'),
    'id': ('Bekam Moksa', 'Bekam yang dipadukan dengan hangat bakaran daun mugwort.'),
  }),
  HijamaType(Icons.fitness_center_rounded, {
    'en': ('Sports Cupping', 'Used by active people around training and recovery.'),
    'bn': ('স্পোর্টস কাপিং', 'খেলাধুলা করা মানুষ অনুশীলন ও বিশ্রামের সময়ে নিয়ে থাকেন।'),
    'ar': ('الحجامة الرياضية', 'يستعملها الرياضيون خلال التدريب والتعافي.'),
    'ur': ('اسپورٹس کپنگ', 'متحرک لوگ مشق اور بحالی کے دوران کرواتے ہیں۔'),
    'id': ('Bekam Olahraga', 'Dipakai orang aktif di sekitar latihan dan pemulihan.'),
  }),
  HijamaType(Icons.adjust_rounded, {
    'en': ('Abdominal Cupping', 'Gentle cupping on the belly area.'),
    'bn': ('অ্যাবডোমিনাল কাপিং', 'পেটের অংশে মৃদু কাপিং।'),
    'ar': ('حجامة البطن', 'حجامة لطيفة على منطقة البطن.'),
    'ur': ('ایبڈومینل کپنگ', 'پیٹ کے حصے پر ہلکی کپنگ۔'),
    'id': ('Bekam Perut', 'Bekam lembut di area perut.'),
  }),
  HijamaType(Icons.accessibility_new_rounded, {
    'en': ('Orthopedic Cupping', 'Focused on muscle and joint areas.'),
    'bn': ('অর্থোপেডিক কাপিং', 'পেশি ও জোড়ার অংশে করা হয়।'),
    'ar': ('حجامة العظام والمفاصل', 'تركّز على مناطق العضلات والمفاصل.'),
    'ur': ('آرتھوپیڈک کپنگ', 'پٹھوں اور جوڑوں کے حصوں پر توجہ دی جاتی ہے۔'),
    'id': ('Bekam Ortopedi', 'Difokuskan pada area otot dan sendi.'),
  }),
  HijamaType(Icons.female_rounded, {
    'en': ('Female Cupping', 'Sessions for women, ideally with a female practitioner.'),
    'bn': ('ফিমেল কাপিং', 'নারীদের জন্য সেশন, সম্ভব হলে নারী থেরাপিস্টের কাছে।'),
    'ar': ('حجامة النساء', 'جلسات للنساء، ويُفضَّل أن تتولاها معالِجة.'),
    'ur': ('فیمیل کپنگ', 'خواتین کے سیشن، بہتر ہے کہ خاتون معالج کرے۔'),
    'id': ('Bekam Wanita', 'Sesi untuk wanita, sebaiknya dengan terapis wanita.'),
  }),
  HijamaType(Icons.male_rounded, {
    'en': ('Male Cupping', 'Sessions for men, ideally with a male practitioner.'),
    'bn': ('মেল কাপিং', 'পুরুষদের জন্য সেশন, সম্ভব হলে পুরুষ থেরাপিস্টের কাছে।'),
    'ar': ('حجامة الرجال', 'جلسات للرجال، ويُفضَّل أن يتولاها معالِج.'),
    'ur': ('میل کپنگ', 'مردوں کے سیشن، بہتر ہے کہ مرد معالج کرے۔'),
    'id': ('Bekam Pria', 'Sesi untuk pria, sebaiknya dengan terapis pria.'),
  }),
  HijamaType(Icons.pool_rounded, {
    'en': ('Aquatic Cupping', 'Cupping done in or alongside warm water therapy.'),
    'bn': ('অ্যাকুয়াটিক কাপিং', 'উষ্ণ পানির থেরাপির ভেতরে বা সঙ্গে করা কাপিং।'),
    'ar': ('الحجامة في الماء', 'حجامة تُجرى داخل العلاج بالماء الدافئ أو معه.'),
    'ur': ('ایکویٹک کپنگ', 'گرم پانی کی تھراپی کے اندر یا ساتھ کی جانے والی کپنگ۔'),
    'id': ('Bekam Akuatik', 'Bekam di dalam atau bersama terapi air hangat.'),
  }),
];

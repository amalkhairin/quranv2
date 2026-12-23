import 'dart:math';

/// Semua kalimat fitur sedekah. Ubah di sini kalau ingin mengganti kata-katanya.
class Quote {
  const Quote(this.text, this.source);
  final String text;
  final String source;
}

class Milestone {
  const Milestone({required this.days, required this.eyebrow, required this.titles, required this.messages, required this.quote});
  final int days;
  final String eyebrow;
  final List<String> titles;
  final List<String> messages;
  final Quote quote;
}

const qBaqarah261 = Quote(
  'Perumpamaan orang yang menginfakkan hartanya di jalan Allah seperti sebutir biji yang menumbuhkan tujuh tangkai, pada setiap tangkai ada seratus biji. Allah melipatgandakan bagi siapa yang Dia kehendaki, dan Allah Mahaluas, Maha Mengetahui.',
  'QS. Al-Baqarah: 261',
);
const qMuslim = Quote('Sedekah tidak akan mengurangi harta.', 'HR. Muslim');
const qRutin = Quote('Amalan yang paling dicintai Allah adalah yang dikerjakan terus-menerus walaupun sedikit.', 'HR. Bukhari dan Muslim');

const List<Milestone> kMilestones = [
  Milestone(
    days: 1,
    eyebrow: 'Check-in pertama',
    titles: ['Bismillah, langkah pertama', 'Awal yang baik'],
    messages: ['Sedekah pertamamu sudah tercatat. Semoga jadi awal kebiasaan yang terus tumbuh.', 'Satu langkah kecil hari ini. Besok kita lanjutkan bersama.'],
    quote: qBaqarah261,
  ),
  Milestone(
    days: 3,
    eyebrow: 'Streak 3 hari',
    titles: ['Tiga hari berturut-turut', 'Apinya mulai menyala'],
    messages: ['Kebiasaan baik mulai terbentuk. Jaga sampai sepekan, ya.', 'Tiga hari tanpa terlewat. Sedikit demi sedikit, lama-lama jadi kebiasaan.'],
    quote: qRutin,
  ),
  Milestone(
    days: 7,
    eyebrow: 'Streak 7 hari',
    titles: ['Sepekan penuh!', 'Satu pekan tanpa putus'],
    messages: ['Tujuh hari berturut-turut bersedekah. MasyaAllah, semoga istiqamah.', 'Seminggu penuh. Sedekah mulai jadi bagian dari harimu.'],
    quote: qMuslim,
  ),
  Milestone(
    days: 10,
    eyebrow: 'Milestone pertama',
    titles: ['Selamat, 10 hari pertama!', '10 hari pertama tercapai'],
    messages: [
      'Kamu sudah sampai di streak 10 hari pertama. Semoga Allah melipatgandakan setiap kebaikannya.',
      'Dua digit pertama! Sepuluh hari sedekah tanpa putus. Jaga terus nyalanya.',
    ],
    quote: qBaqarah261,
  ),
  Milestone(
    days: 30,
    eyebrow: 'Streak 30 hari',
    titles: ['Sebulan penuh bersedekah', '30 hari, MasyaAllah'],
    messages: [
      'Tiga puluh hari tanpa putus. Sedekah sudah jadi kebiasaanmu, bukan sekadar niat.',
      'Satu bulan penuh. Semoga setiap sedekahmu jadi pemberat timbangan kebaikan.',
    ],
    quote: qMuslim,
  ),
  Milestone(
    days: 50,
    eyebrow: 'Streak 50 hari',
    titles: ['50 hari, pertahankan!', 'Setengah jalan menuju 100'],
    messages: [
      'Lima puluh hari berturut-turut. Yang sedikit tapi rutin itulah yang paling dicintai. Pertahankan ya.',
      'Kamu sudah melewati 50 hari. Tinggal setengah jalan lagi menuju 100.',
    ],
    quote: qRutin,
  ),
  Milestone(
    days: 100,
    eyebrow: 'Streak 100 hari',
    titles: ['100 hari tanpa putus', 'Tiga digit!'],
    messages: [
      'Seratus hari bersedekah setiap hari. Semoga Allah menerima dan memberkahi hartamu.',
      'Konsistensimu luar biasa. 100 hari, dan apinya masih menyala.',
    ],
    quote: qBaqarah261,
  ),
  Milestone(
    days: 365,
    eyebrow: 'Streak 1 tahun',
    titles: ['Setahun penuh', '365 hari, Alhamdulillah'],
    messages: [
      'Setiap hari selama setahun kamu menyisihkan sebagian untuk orang lain. Semoga menjadi amal yang diterima.',
      'Satu tahun tanpa putus. Terima kasih sudah menjaga kebiasaan baik ini.',
    ],
    quote: qRutin,
  ),
];

Milestone? milestoneFor(int days) {
  for (final m in kMilestones) {
    if (m.days == days) return m;
  }
  return null;
}

/// Milestone berikutnya setelah [days], atau null kalau semua sudah terlewati.
Milestone? nextMilestone(int days) {
  for (final m in kMilestones) {
    if (m.days > days) return m;
  }
  return null;
}

const List<String> kDailyToasts = [
  'Tercatat. Semoga berkah, streak jadi {n} hari.',
  'Alhamdulillah, {n} hari berturut-turut.',
  'Sudah tercatat hari ini. Sampai jumpa besok.',
  'Semoga diterima. Streak sekarang {n} hari.',
];

class ReminderText {
  const ReminderText(this.title, this.body);
  final String title;
  final String body;
}

const List<ReminderText> kReminders = [
  ReminderText('Sudah sedekah hari ini?', 'Streak {n} hari kamu menunggu. Sedikit pun tidak apa-apa.'),
  ReminderText('Pengingat sedekah', 'Belum ada check-in hari ini. Sedekah kecil tetap berarti.'),
  ReminderText('Jaga nyala apinya', 'Satu sedekah lagi hari ini supaya streak {n} hari tetap menyala.'),
];

const List<ReminderText> kRemindersLate = [
  ReminderText('Hari ini hampir selesai', 'Streak {n} hari akan putus tengah malam nanti. Masih ada waktu untuk sedekah.'),
  ReminderText('Sebelum tidur', 'Belum check-in sedekah hari ini. Streak {n} hari masih bisa diselamatkan.'),
];

const ReminderText kReminderNoStreak = ReminderText('Pengingat sedekah', 'Belum ada check-in hari ini. Yuk mulai streak baru dengan sedekah kecil.');

final Random _random = Random();

T pick<T>(List<T> items) => items[_random.nextInt(items.length)];

String fill(String template, int n) => template.replaceAll('{n}', '$n');

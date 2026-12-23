/// Kota-kota besar di Indonesia untuk memilih lokasi tanpa GPS,
/// juga dipakai untuk memberi nama lokasi GPS ("Sekitar Bandung").
class City {
  const City(this.name, this.province, this.lat, this.lng);
  final String name;
  final String province;
  final double lat;
  final double lng;
}

const List<City> kCities = [
  City('Banda Aceh', 'Aceh', 5.5483, 95.3238),
  City('Lhokseumawe', 'Aceh', 5.1801, 97.1507),
  City('Medan', 'Sumatera Utara', 3.5952, 98.6722),
  City('Pematangsiantar', 'Sumatera Utara', 2.9595, 99.0687),
  City('Padang', 'Sumatera Barat', -0.9471, 100.4172),
  City('Bukittinggi', 'Sumatera Barat', -0.3056, 100.3692),
  City('Pekanbaru', 'Riau', 0.5071, 101.4478),
  City('Batam', 'Kepulauan Riau', 1.0456, 104.0305),
  City('Tanjung Pinang', 'Kepulauan Riau', 0.9186, 104.4554),
  City('Jambi', 'Jambi', -1.6101, 103.6131),
  City('Palembang', 'Sumatera Selatan', -2.9761, 104.7754),
  City('Bengkulu', 'Bengkulu', -3.8004, 102.2655),
  City('Pangkal Pinang', 'Bangka Belitung', -2.1316, 106.1169),
  City('Bandar Lampung', 'Lampung', -5.3971, 105.2668),
  City('Serang', 'Banten', -6.1200, 106.1503),
  City('Tangerang', 'Banten', -6.1783, 106.6319),
  City('Jakarta', 'DKI Jakarta', -6.1754, 106.8272),
  City('Bogor', 'Jawa Barat', -6.5971, 106.8060),
  City('Depok', 'Jawa Barat', -6.4025, 106.7942),
  City('Bekasi', 'Jawa Barat', -6.2383, 106.9756),
  City('Bandung', 'Jawa Barat', -6.9175, 107.6191),
  City('Cirebon', 'Jawa Barat', -6.7320, 108.5523),
  City('Tasikmalaya', 'Jawa Barat', -7.3274, 108.2207),
  City('Semarang', 'Jawa Tengah', -6.9667, 110.4167),
  City('Solo (Surakarta)', 'Jawa Tengah', -7.5755, 110.8243),
  City('Purwokerto', 'Jawa Tengah', -7.4245, 109.2396),
  City('Tegal', 'Jawa Tengah', -6.8694, 109.1402),
  City('Yogyakarta', 'DI Yogyakarta', -7.7956, 110.3695),
  City('Surabaya', 'Jawa Timur', -7.2575, 112.7521),
  City('Malang', 'Jawa Timur', -7.9666, 112.6326),
  City('Kediri', 'Jawa Timur', -7.8480, 112.0178),
  City('Jember', 'Jawa Timur', -8.1845, 113.6681),
  City('Banyuwangi', 'Jawa Timur', -8.2192, 114.3691),
  City('Denpasar', 'Bali', -8.6705, 115.2126),
  City('Mataram', 'Nusa Tenggara Barat', -8.5833, 116.1167),
  City('Bima', 'Nusa Tenggara Barat', -8.4605, 118.7270),
  City('Kupang', 'Nusa Tenggara Timur', -10.1772, 123.6070),
  City('Pontianak', 'Kalimantan Barat', -0.0263, 109.3425),
  City('Palangka Raya', 'Kalimantan Tengah', -2.2161, 113.9135),
  City('Banjarmasin', 'Kalimantan Selatan', -3.3186, 114.5944),
  City('Samarinda', 'Kalimantan Timur', -0.5022, 117.1536),
  City('Balikpapan', 'Kalimantan Timur', -1.2379, 116.8529),
  City('Tarakan', 'Kalimantan Utara', 3.3000, 117.6333),
  City('Makassar', 'Sulawesi Selatan', -5.1477, 119.4327),
  City('Parepare', 'Sulawesi Selatan', -4.0135, 119.6255),
  City('Palu', 'Sulawesi Tengah', -0.8917, 119.8707),
  City('Kendari', 'Sulawesi Tenggara', -3.9985, 122.5129),
  City('Gorontalo', 'Gorontalo', 0.5435, 123.0568),
  City('Manado', 'Sulawesi Utara', 1.4748, 124.8421),
  City('Mamuju', 'Sulawesi Barat', -2.6748, 118.8886),
  City('Ambon', 'Maluku', -3.6954, 128.1814),
  City('Ternate', 'Maluku Utara', 0.7833, 127.3667),
  City('Sorong', 'Papua Barat Daya', -0.8762, 131.2558),
  City('Manokwari', 'Papua Barat', -0.8615, 134.0620),
  City('Jayapura', 'Papua', -2.5337, 140.7181),
  City('Merauke', 'Papua Selatan', -8.4932, 140.4018),
];

/// Kota terdekat dari koordinat, untuk label lokasi GPS.
City nearestCity(double lat, double lng) {
  City best = kCities.first;
  var bestDist = double.infinity;
  for (final c in kCities) {
    final d = (c.lat - lat) * (c.lat - lat) + (c.lng - lng) * (c.lng - lng);
    if (d < bestDist) {
      bestDist = d;
      best = c;
    }
  }
  return best;
}

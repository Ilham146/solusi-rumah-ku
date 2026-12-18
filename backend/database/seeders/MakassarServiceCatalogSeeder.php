<?php

namespace Database\Seeders;

use App\Models\Service;
use App\Models\ServiceCategory;
use App\Models\ServicePricing;
use Illuminate\Database\Seeder;

class MakassarServiceCatalogSeeder extends Seeder
{
    public function run(): void
    {
        $categories = [
            ['slug' => 'pendingin-elektronik', 'name' => 'Pendingin & Elektronik', 'icon' => 'ac_unit', 'sort_order' => 1],
            ['slug' => 'kelistrikan', 'name' => 'Kelistrikan', 'icon' => 'bolt', 'sort_order' => 2],
            ['slug' => 'air-pipa', 'name' => 'Air & Pipa', 'icon' => 'water_drop', 'sort_order' => 3],
            ['slug' => 'bangunan-perbaikan', 'name' => 'Bangunan & Perbaikan', 'icon' => 'home_repair_service', 'sort_order' => 4],
            ['slug' => 'keamanan-akses', 'name' => 'Keamanan & Akses', 'icon' => 'key', 'sort_order' => 5],
            ['slug' => 'kebersihan', 'name' => 'Kebersihan', 'icon' => 'cleaning_services', 'sort_order' => 6],
        ];

        $categoryIds = [];
        foreach ($categories as $cat) {
            $model = ServiceCategory::firstOrCreate(
                ['slug' => $cat['slug']],
                [
                    'name' => $cat['name'],
                    'icon' => $cat['icon'],
                    'sort_order' => $cat['sort_order'],
                    'is_active' => true,
                ],
            );
            $categoryIds[$cat['slug']] = $model->id;
        }

        $services = [
            // 9 Layanan Reguler Awal Makassar
            [
                'slug' => 'servis-ac',
                'category' => 'pendingin-elektronik',
                'name' => 'Cuci & Servis AC',
                'description' => 'Cuci unit indoor/outdoor, pengecekan freon, dan perbaikan dasar AC rumah.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 60,
                'base_price' => 75000,
                'sort_order' => 1,
            ],
            [
                'slug' => 'servis-mesin-cuci-kulkas',
                'category' => 'pendingin-elektronik',
                'name' => 'Servis Mesin Cuci & Kulkas',
                'description' => 'Diagnosa dan perbaikan mesin cuci atau kulkas tidak dingin/bocor.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 90,
                'base_price' => 110000,
                'sort_order' => 2,
            ],
            [
                'slug' => 'instalasi-listrik',
                'category' => 'kelistrikan',
                'name' => 'Perbaikan & Instalasi Listrik',
                'description' => 'Pemasangan saklar, stop kontak, lampu, dan pengecekan jalur listrik ringan.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 60,
                'base_price' => 85000,
                'sort_order' => 3,
            ],
            [
                'slug' => 'pipa-bocor-mampet',
                'category' => 'air-pipa',
                'name' => 'Pipa Bocor & Saluran Mampet',
                'description' => 'Perbaikan kran, pipa bocor ringan, serta pelancaran saluran air mampet.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 90,
                'base_price' => 100000,
                'sort_order' => 4,
            ],
            [
                'slug' => 'pompa-air-toren',
                'category' => 'air-pipa',
                'name' => 'Pompa Air & Bersih Toren',
                'description' => 'Servis pompa air rumah tangga dan pengurasan/pembersihan tandon air.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 120,
                'base_price' => 120000,
                'sort_order' => 5,
            ],
            [
                'slug' => 'atap-bocor-rembes',
                'category' => 'bangunan-perbaikan',
                'name' => 'Atap Bocor & Anti Rembes',
                'description' => 'Inspeksi titik rembesan, penambalan sementara, dan pelapisan waterproof.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 120,
                'base_price' => 150000,
                'sort_order' => 6,
            ],
            [
                'slug' => 'tukang-serbaguna',
                'category' => 'bangunan-perbaikan',
                'name' => 'Tukang Serbaguna',
                'description' => 'Pemasangan rak, engsel, cat ringan, dan perbaikan kecil di sekitar rumah.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 90,
                'base_price' => 100000,
                'sort_order' => 7,
            ],
            [
                'slug' => 'kunci-pintu-jendela',
                'category' => 'keamanan-akses',
                'name' => 'Servis Kunci, Pintu & Jendela',
                'description' => 'Penggantian silinder kunci, perbaikan handle, dan penyetelan pintu/jendela.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 60,
                'base_price' => 90000,
                'sort_order' => 8,
            ],
            [
                'slug' => 'home-cleaning',
                'category' => 'kebersihan',
                'name' => 'General Cleaning Rumah',
                'description' => 'Pembersihan menyeluruh area ruang tamu, kamar, dapur, dan kamar mandi.',
                'is_emergency' => false,
                'safety_disclaimer' => null,
                'duration' => 180,
                'base_price' => 150000,
                'sort_order' => 9,
            ],

            // 5 Kategori SOS Rumah
            [
                'slug' => 'sos-korsleting-listrik',
                'category' => 'kelistrikan',
                'name' => 'Korsleting / Listrik Padam Darurat',
                'description' => 'Penanganan cepat gangguan korsleting dan listrik padam mendadak.',
                'is_emergency' => true,
                'safety_disclaimer' => 'Jika muncul api, asap, atau bau kabel terbakar, segera matikan MCB utama (bila aman), jauhi sumber listrik, dan hubungi 113 (Pemadam), 112, atau PLN 123. Teknisi mitra bukan tim pemadam darurat.',
                'duration' => 60,
                'base_price' => 150000,
                'sort_order' => 101,
            ],
            [
                'slug' => 'sos-pipa-pecah-banjir',
                'category' => 'air-pipa',
                'name' => 'Pipa Pecah / Bocor Air Deras',
                'description' => 'Penanganan darurat kebocoran air deras di dalam rumah.',
                'is_emergency' => true,
                'safety_disclaimer' => 'Tutup stop kran utama/meteran PDAM bila aman dan matikan aliran listrik di area yang tergenang untuk mencegah sengatan sebelum teknisi tiba.',
                'duration' => 60,
                'base_price' => 150000,
                'sort_order' => 102,
            ],
            [
                'slug' => 'sos-terkunci-pintu',
                'category' => 'keamanan-akses',
                'name' => 'Terkunci / Kunci Pintu Macet',
                'description' => 'Bantuan pembukaan dan perbaikan kunci pintu darurat.',
                'is_emergency' => true,
                'safety_disclaimer' => 'Siapkan bukti kepemilikan atau domisili sebelum pembukaan pintu. Bila ada kondisi bahaya langsung di dalam (anak/lansia/kompor menyala), hubungi 112 atau 113.',
                'duration' => 45,
                'base_price' => 150000,
                'sort_order' => 103,
            ],
            [
                'slug' => 'sos-atap-jebol-badai',
                'category' => 'bangunan-perbaikan',
                'name' => 'Atap Bocor Parah / Plafon Rawan Roboh',
                'description' => 'Pengamanan darurat kebocoran berat atau plafon rusak akibat cuaca.',
                'is_emergency' => true,
                'safety_disclaimer' => 'Evakuasi area di bawah plafon yang melendung/retak, putus aliran listrik ruangan terkait, dan jangan naik ke atap saat hujan lebat, petir, atau angin kencang.',
                'duration' => 90,
                'base_price' => 200000,
                'sort_order' => 104,
            ],
            [
                'slug' => 'sos-pompa-air-mati',
                'category' => 'air-pipa',
                'name' => 'Pompa Air / Air Bersih Mati Total',
                'description' => 'Pemeriksaan darurat pompa air mati mendadak agar pasokan kembali normal.',
                'is_emergency' => true,
                'safety_disclaimer' => 'Matikan saklar pompa untuk mencegah motor terbakar atau korsleting, lalu cek kondisi pasokan listrik dan tandon/PDAM sebelum pemeriksaan.',
                'duration' => 60,
                'base_price' => 140000,
                'sort_order' => 105,
            ],
        ];

        $now = now('Asia/Makassar');

        foreach ($services as $item) {
            $service = Service::firstOrCreate(
                ['slug' => $item['slug']],
                [
                    'service_category_id' => $categoryIds[$item['category']],
                    'name' => $item['name'],
                    'description' => $item['description'],
                    'is_emergency' => $item['is_emergency'],
                    'safety_disclaimer' => $item['safety_disclaimer'],
                    'estimated_duration_min' => $item['duration'],
                    'sort_order' => $item['sort_order'],
                    'is_active' => true,
                ],
            );

            ServicePricing::firstOrCreate(
                [
                    'service_id' => $service->id,
                    'region_code' => 'ID-SN-MKS',
                    'is_active' => true,
                ],
                [
                    'pricing_model' => 'fixed_base',
                    'base_price' => $item['base_price'],
                    'currency' => 'IDR',
                    'unit_label' => 'per kunjungan',
                    'effective_from' => $now,
                ],
            );
        }
    }
}

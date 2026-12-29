import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('geodinas_local.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getApplicationDocumentsDirectory();
    final path = join(dbPath.path, filePath);
    // Dinaikkan ke version: 2 agar tabel lama otomatis diperbarui tanpa perlu uninstal aplikasi
    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. Tabel Users: Menyimpan kredensial tiruan agar fungsi login tetap bisa diuji luring
    await db.execute('''
      CREATE TABLE users (
        nip TEXT PRIMARY KEY,
        password TEXT
      )
    ''');

    // 2. Tabel Jadwal: Menyimpan daftar tugas dinas statis (pengganti GET API)
    await db.execute('''
      CREATE TABLE jadwal (
        kd_jadwal INTEGER PRIMARY KEY,
        nama_kegiatan TEXT,
        tujuan TEXT
      )
    ''');

    // 3. Tabel Draft Kunjungan: Menyimpan hasil geotagging saat di luar kantor
    await db.execute('''
      CREATE TABLE draft_kunjungan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        latitude REAL,
        longitude REAL,
        waktu TEXT,
        foto_path TEXT
      )
    ''');

    // Suntik akun uji coba bawaan secara otomatis
    await db.insert(
      'users',
      {'nip': 'admin', 'password': '123'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    // Suntik 1 jadwal dinas tiruan untuk pengujian luring
    await db.insert(
      'jadwal',
      {
        'kd_jadwal': 1,
        'nama_kegiatan': 'Monitoring Koperasi Luring',
        'tujuan': 'Koperasi Makmur Jaya - Bandung',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Fungsi otomatis untuk mereset tabel jika versi database dinaikkan
  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    await db.execute('DROP TABLE IF EXISTS users');
    await db.execute('DROP TABLE IF EXISTS jadwal');
    await db.execute('DROP TABLE IF EXISTS kunjungan');
    await db.execute('DROP TABLE IF EXISTS draft_kunjungan');
    await _createDB(db, newVersion);
  }
}
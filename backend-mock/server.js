require('dotenv').config();
const express = require('express');
const cors = require('cors');
const multer = require('multer');
const crypto = require('crypto');
const { Pool } = require('pg');

const app = express();
const PORT = process.env.PORT || 3000;
const upload = multer({ storage: multer.memoryStorage() });

// Pengaturan proxy agar Ngrok otomatis membaca protokol HTTPS
app.set('trust proxy', true);

app.use(cors());
app.use(express.json());

// Log setiap request masuk ke terminal VS Code
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()}  ${req.method} ${req.originalUrl}`);
  next();
});

// ==========================================
// 1. KONEKSI KE POSTGRESQL (geodinas_db)
// ==========================================
const db = new Pool({
  user: process.env.DB_USER || 'postgres',
  host: process.env.DB_HOST || 'localhost',
  database: process.env.DB_NAME || 'geodinas_db',
  password: process.env.DB_PASSWORD || '123',
  port: process.env.DB_PORT || 5432,
});

// Penyimpanan sesi token aktif di memori server
const activeTokens = new Map();

// Inisialisasi dan verifikasi koneksi database
async function initDatabase() {
  try {
    const client = await db.connect();
    console.log('Terhubung sukses ke Database PostgreSQL: geodinas_db');
    client.release();

    await db.query(`
      CREATE TABLE IF NOT EXISTS users (
        username VARCHAR(50) PRIMARY KEY,
        password VARCHAR(255) NOT NULL,
        name VARCHAR(100) NOT NULL,
        type VARCHAR(20) DEFAULT 'pegawai'
      );
    `);

    // Pastikan kolom username_pegawai tersedia untuk multi-user
    await db.query(`
      CREATE TABLE IF NOT EXISTS jadwal (
        kd_perjalanan INTEGER PRIMARY KEY,
        kd_jadwal INTEGER,
        nama_kegiatan VARCHAR(255) NOT NULL,
        tujuan VARCHAR(255) NOT NULL,
        tanggal_mulai DATE,
        tanggal_selesai DATE,
        tanggal_mulai_label VARCHAR(50),
        tanggal_selesai_label VARCHAR(50),
        lama_hari INTEGER,
        status INTEGER DEFAULT 1,
        dapat_dibuat_bukti BOOLEAN DEFAULT TRUE,
        kdbukti VARCHAR(50),
        is_aktif INTEGER DEFAULT 0,
        lat_aktif NUMERIC(10, 6),
        lng_aktif NUMERIC(10, 6),
        ip_aktif VARCHAR(50),
        username_pegawai VARCHAR(50) 
      );
    `);

    await db.query(`
      CREATE TABLE IF NOT EXISTS bukti (
        id SERIAL PRIMARY KEY,
        kd_perjalanan INTEGER,
        kdbukti VARCHAR(50),
        sub VARCHAR(20),
        jenis VARCHAR(20),
        utk VARCHAR(5),
        nama_lokasi VARCHAR(255),
        nama_pejabat VARCHAR(100),
        jabatan_pejabat VARCHAR(100),
        peserta TEXT,
        nama_penginapan VARCHAR(255),
        nomor_kamar VARCHAR(50),
        latitude VARCHAR(50) NOT NULL,
        longitude VARCHAR(50) NOT NULL,
        waktu TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
        ukuran_foto INTEGER,
        foto_mimetype VARCHAR(50),
        foto_buffer BYTEA,
        username VARCHAR(50)
      );
    `);

    // Suntik akun default bawaan
    await db.query(`
      INSERT INTO users (username, password, name, type) VALUES 
      ('glory.hardy', '123', 'Glory Hardy Febriando Sianturi', 'pegawai'),
      ('Asep.Dex', '123', 'Asep Dex Sinaga', 'pegawai'),
      ('admin', '123', 'Administrator GeoDinas', 'admin')
      ON CONFLICT (username) DO NOTHING;
    `);

  } catch (err) {
    console.error('Inisialisasi Database PostgreSQL Gagal:', err.message);
  }
}

initDatabase();

// ==========================================
// 2. FUNGSI PEMBANTU (HELPERS)
// ==========================================
async function buildJadwalAktifObject(usernamePegawai) {
  // Otomatis nonaktifkan jadwal aktif yang sudah melewati batas H+1 HANYA milik user yang login
  await db.query(`
    UPDATE jadwal
    SET is_aktif = 0
    WHERE is_aktif = 1
      AND username_pegawai = $1
      AND (
        (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date < (tanggal_mulai - INTERVAL '1 day')::date
        OR
        (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date > (tanggal_selesai + INTERVAL '1 day')::date
      )
  `, [usernamePegawai]);

  const { rows } = await db.query(
    'SELECT * FROM jadwal WHERE is_aktif = 1 AND username_pegawai = $1 LIMIT 1',
    [usernamePegawai]
  );
  if (rows.length === 0) return null;
  const row = rows[0];

  const datangRes = await db.query("SELECT COUNT(*) as c FROM bukti WHERE kdbukti = $1 AND utk = 'd' AND username = $2", [row.kdbukti, usernamePegawai]);
  const pulangRes = await db.query("SELECT COUNT(*) as c FROM bukti WHERE kdbukti = $1 AND utk = 'p' AND username = $2", [row.kdbukti, usernamePegawai]);
  const hotelRes = await db.query("SELECT COUNT(*) as c FROM bukti WHERE kdbukti = $1 AND utk = 'h' AND username = $2", [row.kdbukti, usernamePegawai]);

  const lastKunjunganRes = await db.query(
    "SELECT id, utk, nama_lokasi FROM bukti WHERE kdbukti = $1 AND jenis = 'kunjungan' AND username = $2 ORDER BY id DESC LIMIT 1",
    [row.kdbukti, usernamePegawai]
  );
  const lastKunjungan = lastKunjunganRes.rows[0];

  let berikutnya;
  if (!lastKunjungan) {
    berikutnya = {
      utk: 'd',
      label_tombol: 'Simpan Bukti Datang',
      wajib_diisi: ['nama_lokasi', 'foto'],
      prefill: { nama_lokasi: row.tujuan },
    };
  } else if (lastKunjungan.utk === 'd') {
    berikutnya = {
      utk: 'p',
      label_tombol: 'Simpan Bukti Pulang',
      wajib_diisi: ['nama_pejabat', 'jabatan_pejabat', 'foto'],
      prefill: { nama_lokasi: lastKunjungan.nama_lokasi },
    };
  } else {
    berikutnya = {
      utk: 'd',
      label_tombol: 'Simpan Bukti Datang',
      wajib_diisi: ['nama_lokasi', 'foto'],
      prefill: { nama_lokasi: null },
    };
  }

  return {
    kd_perjalanan: row.kd_perjalanan,
    kd_jadwal: row.kd_jadwal,
    nama_kegiatan: row.nama_kegiatan,
    tujuan: row.tujuan,
    tanggal_mulai: row.tanggal_mulai,
    tanggal_selesai: row.tanggal_selesai,
    tanggal_mulai_label: row.tanggal_mulai_label,
    tanggal_selesai_label: row.tanggal_selesai_label,
    lama_hari: row.lama_hari,
    status: row.status,
    dapat_dibuat_bukti: Boolean(row.dapat_dibuat_bukti),
    kdbukti: row.kdbukti,
    latitude: parseFloat(row.lat_aktif) || -6.2,
    longitude: parseFloat(row.lng_aktif) || 106.81,
    ip_address: row.ip_aktif || '127.0.0.1',
    ringkasan: {
      datang: parseInt(datangRes.rows[0].c, 10) || 0,
      pulang: parseInt(pulangRes.rows[0].c, 10) || 0,
      penginapan: parseInt(hotelRes.rows[0].c, 10) || 0,
    },
    berikutnya: berikutnya,
  };
}

function formatBuktiRow(b, req) {
  const host = req.get('host');
  const protocol = req.headers['x-forwarded-proto'] || req.protocol;
  const fotoUrl = `${protocol}://${host}/api/v1/riwayat/${b.kdbukti}/${b.sub}/foto`;

  if (b.jenis === 'penginapan') {
    return {
      kdbukti: b.kdbukti,
      sub: String(b.sub),
      jenis: 'penginapan',
      utk: 'h',
      nama_penginapan: b.nama_penginapan,
      nomor_kamar: b.nomor_kamar,
      latitude: b.latitude,
      longitude: b.longitude,
      waktu: b.waktu,
      foto_url: fotoUrl,
      ukuran_foto: b.ukuran_foto,
    };
  }

  return {
    kdbukti: b.kdbukti,
    sub: String(b.sub),
    jenis: 'kunjungan',
    utk: b.utk,
    nama_lokasi: b.nama_lokasi,
    nama_pejabat: b.nama_pejabat,
    jabatan_pejabat: b.jabatan_pejabat,
    peserta: b.peserta,
    latitude: b.latitude,
    longitude: b.longitude,
    waktu: b.waktu,
    foto_url: fotoUrl,
    ukuran_foto: b.ukuran_foto,
  };
}

const BUKTI_COLUMNS_NO_BLOB = `
  id, kd_perjalanan, kdbukti, sub, jenis, utk,
  nama_lokasi, nama_pejabat, jabatan_pejabat, peserta,
  nama_penginapan, nomor_kamar, latitude, longitude, waktu, ukuran_foto, username
`;

const router = express.Router();

function auth(req, res, next) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    return res.status(401).json({
      success: false,
      message: 'Tidak terautentikasi. Header Authorization tidak ditemukan.',
    });
  }

  const token = header.slice(7).trim();
  const sessionUser = activeTokens.get(token);

  if (!sessionUser) {
    return res.status(401).json({
      success: false,
      message: 'Sesi login tidak valid atau telah berakhir. Silakan login ulang.',
    });
  }

  req.user = sessionUser;
  req.token = token;
  next();
}

// ==========================================
// 3. RUTE ENDPOINT REST API
// ==========================================

// ---- A. Sistem ----
router.get('/ping', (req, res) => {
  res.json({
    success: true,
    message: 'Geodinas Backend & PostgreSQL aktif.',
    data: {
      env: 'development',
      database: 'PostgreSQL (geodinas_db)',
      server_at: new Date().toISOString(),
    },
  });
});

// ---- B. Autentikasi ----
router.post('/auth/login', async (req, res) => {
  try {
    const username = (req.body.username || '').trim();
    const password = String(req.body.password || '');

    if (!username || !password) {
      return res.status(400).json({
        success: false,
        message: 'Username dan password wajib diisi.',
      });
    }

    const { rows } = await db.query(
      'SELECT username, password, name, type FROM users WHERE LOWER(username) = LOWER($1) LIMIT 1',
      [username]
    );
    const user = rows[0];

    if (!user || user.password !== password) {
      return res.status(401).json({
        success: false,
        message: 'Username tidak terdaftar atau password salah.',
      });
    }

    const token = `lpdb-${user.username}-${crypto.randomBytes(16).toString('hex')}`;
    const userPayload = {
      type: user.type || 'pegawai',
      username: user.username,
      name: user.name,
    };
    activeTokens.set(token, userPayload);

    res.json({
      success: true,
      message: 'Login berhasil.',
      data: {
        token: token,
        token_type: 'Bearer',
        expires_at: '2026-12-31 23:59:59',
        timezone: req.body.timezone || 'Asia/Jakarta',
        user: userPayload,
      },
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.post('/auth/logout', auth, (req, res) => {
  activeTokens.delete(req.token);
  res.json({ success: true, message: 'Logout berhasil. Sesi telah dicabut.' });
});

// ---- C. Jadwal Dinas ----
router.get('/jadwal', auth, async (req, res) => {
  try {
    const usernameLogin = req.user.username;

    // OTANG KIRI: Kueri ini mengunci 100% data HANYA untuk pemiliknya
    const { rows } = await db.query(`
      SELECT *,
        (
          (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date >= (tanggal_mulai - INTERVAL '1 day')::date
          AND
          (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date <= (tanggal_selesai + INTERVAL '1 day')::date
        ) AS akses_terbuka
      FROM jadwal
      WHERE username_pegawai = $1
      ORDER BY tanggal_mulai ASC, kd_perjalanan ASC
    `, [usernameLogin]);

    const data = rows.map((r) => ({
      kd_perjalanan: r.kd_perjalanan,
      kd_jadwal: r.kd_jadwal,
      nama_kegiatan: r.nama_kegiatan,
      tujuan: r.tujuan,
      tanggal_mulai: r.tanggal_mulai,
      tanggal_selesai: r.tanggal_selesai,
      tanggal_mulai_label: r.tanggal_mulai_label,
      tanggal_selesai_label: r.tanggal_selesai_label,
      lama_hari: r.lama_hari,
      status: r.akses_terbuka ? 1 : 0,
      dapat_dibuat_bukti: Boolean(r.akses_terbuka),
      kdbukti: r.kdbukti,
    }));

    res.json({ success: true, data });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.post('/jadwal', auth, async (req, res) => {
  try {
    const {
      kd_perjalanan,
      kd_jadwal,
      nama_kegiatan,
      tujuan,
      tanggal_mulai,
      tanggal_selesai,
      tanggal_mulai_label,
      tanggal_selesai_label,
      lama_hari,
    } = req.body;

    if (!kd_perjalanan || !nama_kegiatan || !tujuan) {
      return res.status(400).json({
        success: false,
        message: 'kd_perjalanan, nama_kegiatan, dan tujuan wajib diisi.',
      });
    }

    const usernameLogin = req.user.username;

    await db.query(
      `INSERT INTO jadwal (
        kd_perjalanan, kd_jadwal, nama_kegiatan, tujuan,
        tanggal_mulai, tanggal_selesai, tanggal_mulai_label, tanggal_selesai_label,
        lama_hari, status, dapat_dibuat_bukti, username_pegawai
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 1, TRUE, $10)
      ON CONFLICT (kd_perjalanan) DO UPDATE SET 
        nama_kegiatan = EXCLUDED.nama_kegiatan,
        tujuan = EXCLUDED.tujuan,
        username_pegawai = EXCLUDED.username_pegawai`,
      [
        Number(kd_perjalanan),
        Number(kd_jadwal || kd_perjalanan),
        nama_kegiatan,
        tujuan,
        tanggal_mulai || '2026-11-13',
        tanggal_selesai || '2026-11-15',
        tanggal_mulai_label || '13 Nov 2026',
        tanggal_selesai_label || '15 Nov 2026',
        Number(lama_hari || 3),
        usernameLogin
      ]
    );

    res.status(201).json({
      success: true,
      message: 'Tugas perjalanan dinas baru berhasil disimpan ke PostgreSQL.',
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.get('/jadwal-aktif', auth, async (req, res) => {
  try {
    const aktif = await buildJadwalAktifObject(req.user.username);
    res.json({ success: true, data: aktif });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.put('/jadwal-aktif', auth, async (req, res) => {
  try {
    const { kd_perjalanan, latitude, longitude, ip_address } = req.body;
    if (kd_perjalanan == null) {
      return res.status(422).json({ success: false, message: 'kd_perjalanan wajib diisi.' });
    }

    const usernameLogin = req.user.username;

    const { rows } = await db.query(
      `SELECT *,
        (
          (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date >= (tanggal_mulai - INTERVAL '1 day')::date
          AND
          (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::date <= (tanggal_selesai + INTERVAL '1 day')::date
        ) AS akses_terbuka
      FROM jadwal
      WHERE kd_perjalanan = $1 AND username_pegawai = $2`,
      [Number(kd_perjalanan), usernameLogin]
    );

    const jadwal = rows[0];
    if (!jadwal) {
      return res.status(404).json({ success: false, message: 'Jadwal perjalanan dinas tidak ditemukan atau bukan milik Anda.' });
    }

    if (!jadwal.akses_terbuka) {
      return res.status(403).json({
        success: false,
        message: `Jadwal ${jadwal.tujuan} terkunci. Hanya dapat diakses 1 hari sebelum mulai hingga 1 hari setelah selesai.`,
      });
    }

    const kdbukti = jadwal.kdbukti || `B${Date.now().toString().slice(-8)}`;

    await db.query('UPDATE jadwal SET is_aktif = 0 WHERE username_pegawai = $1', [usernameLogin]);
    await db.query(
      `UPDATE jadwal SET 
        is_aktif = 1, 
        kdbukti = $1, 
        dapat_dibuat_bukti = TRUE,
        lat_aktif = $2,
        lng_aktif = $3,
        ip_aktif = $4
       WHERE kd_perjalanan = $5 AND username_pegawai = $6`,
      [kdbukti, latitude || -6.2, longitude || 106.81, ip_address || '127.0.0.1', Number(kd_perjalanan), usernameLogin]
    );

    res.json({
      success: true,
      message: 'Jadwal dinas siap dikerjakan.',
      data: {
        kd_perjalanan: Number(kd_perjalanan),
        kdbukti: kdbukti,
        baru_dibuat: !jadwal.kdbukti,
      },
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

// Endpoint untuk membatalkan penugasan aktif di server
router.delete('/jadwal-aktif', auth, async (req, res) => {
  try {
    const usernameLogin = req.user.username;
    await db.query('UPDATE jadwal SET is_aktif = 0 WHERE username_pegawai = $1', [usernameLogin]);
    res.json({ success: true, message: 'Pilihan jadwal aktif berhasil dibatalkan.' });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

// ---- D. Bukti & Geotag ----
router.get('/bukti/peserta-tag', auth, (req, res) => {
  res.json({ success: true, data: [] });
});

router.post('/bukti/kunjungan', auth, upload.single('foto'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(422).json({ success: false, message: 'Foto wajib diunggah.' });
    }

    const usernameLogin = req.user.username;
    const aktif = await buildJadwalAktifObject(usernameLogin);
    if (!aktif) {
      return res.status(409).json({
        success: false,
        message: 'Belum ada jadwal dinas aktif yang dipilih. Silakan pilih jadwal di Beranda terlebih dahulu.',
      });
    }

    const kdbukti = aktif.kdbukti;
    const kdPerjalanan = aktif.kd_perjalanan;

    const maxSubRes = await db.query(
      "SELECT COALESCE(MAX(NULLIF(regexp_replace(sub, '\\D', '', 'g'), '')::INTEGER), 0) as maxsub FROM bukti WHERE kdbukti = $1",
      [kdbukti]
    );
    const sub = String(parseInt(maxSubRes.rows[0].maxsub, 10) + 1);

    const tipeKunjungan = req.body.utk || (aktif.berikutnya?.utk || 'd');

    let namaLokasi = (req.body.nama_lokasi || '').trim();
    if (!namaLokasi) {
      if (tipeKunjungan === 'p') {
        const lastDatang = await db.query(
          "SELECT nama_lokasi FROM bukti WHERE kdbukti = $1 AND jenis = 'kunjungan' AND utk = 'd' AND username = $2 ORDER BY id DESC LIMIT 1",
          [kdbukti, usernameLogin]
        );
        namaLokasi = lastDatang.rows[0]?.nama_lokasi || aktif.tujuan;
      } else {
        namaLokasi = aktif.tujuan;
      }
    }

    const namaPejabat = (req.body.nama_pejabat || '').trim();
    const jabatanPejabat = (req.body.jabatan_pejabat || '').trim();
    const peserta = Array.isArray(req.body['tag[]'])
      ? req.body['tag[]'].join(',')
      : req.body['tag[]'] || req.body.tag || '';
    const latitude = String(req.body.latitude || '-6.200000');
    const longitude = String(req.body.longitude || '106.816666');

    const insertRes = await db.query(
      `INSERT INTO bukti (
        kd_perjalanan, kdbukti, sub, jenis, utk,
        nama_lokasi, nama_pejabat, jabatan_pejabat, peserta,
        latitude, longitude, ukuran_foto, foto_mimetype, foto_buffer, username
      ) VALUES ($1, $2, $3, 'kunjungan', $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
      RETURNING ${BUKTI_COLUMNS_NO_BLOB}`,
      [
        kdPerjalanan,
        kdbukti,
        sub,
        tipeKunjungan,
        namaLokasi,
        namaPejabat,
        jabatanPejabat,
        peserta,
        latitude,
        longitude,
        req.file.size,
        req.file.mimetype || 'image/jpeg',
        req.file.buffer,
        usernameLogin
      ]
    );

    // Proses Tagging: Duplikasi bukti untuk setiap peserta yang valid
    const daftarTag = peserta ? peserta.split(',').map(u => u.trim()).filter(u => u.length > 0) : [];
    for (const rekanUsername of daftarTag) {
      if (rekanUsername.toLowerCase() === usernameLogin.toLowerCase()) continue; 
      
      const cekUser = await db.query('SELECT username FROM users WHERE LOWER(username) = LOWER($1)', [rekanUsername]);
      if (cekUser.rows.length > 0) {
        const validUser = cekUser.rows[0].username;
        const maxSubRekan = await db.query(
          "SELECT COALESCE(MAX(NULLIF(regexp_replace(sub, '\\D', '', 'g'), '')::INTEGER), 0) as maxsub FROM bukti WHERE kdbukti = $1",
          [kdbukti]
        );
        const subRekan = String(parseInt(maxSubRekan.rows[0].maxsub, 10) + 1);

        await db.query(
          `INSERT INTO bukti (
            kd_perjalanan, kdbukti, sub, jenis, utk,
            nama_lokasi, nama_pejabat, jabatan_pejabat, peserta,
            latitude, longitude, ukuran_foto, foto_mimetype, foto_buffer, username
          ) VALUES ($1, $2, $3, 'kunjungan', $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)`,
          [
            kdPerjalanan,
            kdbukti,
            subRekan,
            tipeKunjungan,
            namaLokasi,
            namaPejabat,
            jabatanPejabat,
            peserta,
            latitude,
            longitude,
            req.file.size,
            req.file.mimetype || 'image/jpeg',
            req.file.buffer,
            validUser
          ]
        );
      }
    }

    const updatedAktif = await buildJadwalAktifObject(usernameLogin);

    res.status(201).json({
      success: true,
      message: 'Bukti perjalanan dinas berhasil disimpan ke PostgreSQL.',
      data: {
        ...formatBuktiRow(insertRes.rows[0], req),
        ringkasan: updatedAktif ? updatedAktif.ringkasan : { datang: 1, pulang: 0, penginapan: 0 },
        berikutnya: updatedAktif ? updatedAktif.berikutnya : null,
      },
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.post('/bukti/penginapan', auth, upload.single('foto'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(422).json({ success: false, message: 'Foto wajib diunggah.' });
    }

    const usernameLogin = req.user.username;
    const aktif = await buildJadwalAktifObject(usernameLogin);
    if (!aktif) {
      return res.status(409).json({
        success: false,
        message: 'Belum ada jadwal dinas aktif yang dipilih. Silakan pilih jadwal di Beranda terlebih dahulu.',
      });
    }

    const kdbukti = aktif.kdbukti;
    const kdPerjalanan = aktif.kd_perjalanan;

    const maxSubRes = await db.query(
      "SELECT COALESCE(MAX(NULLIF(regexp_replace(sub, '\\D', '', 'g'), '')::INTEGER), 0) as maxsub FROM bukti WHERE kdbukti = $1",
      [kdbukti]
    );
    const sub = String(parseInt(maxSubRes.rows[0].maxsub, 10) + 1);

    const namaPenginapan = (req.body.nama_penginapan || 'Hotel').trim();
    const nomorKamar = (req.body.nomor_kamar || '-').trim();
    const latitude = String(req.body.latitude || '-6.200000');
    const longitude = String(req.body.longitude || '106.816666');

    const insertRes = await db.query(
      `INSERT INTO bukti (
        kd_perjalanan, kdbukti, sub, jenis, utk,
        nama_penginapan, nomor_kamar, latitude, longitude,
        ukuran_foto, foto_mimetype, foto_buffer, username
      ) VALUES ($1, $2, $3, 'penginapan', 'h', $4, $5, $6, $7, $8, $9, $10, $11)
      RETURNING ${BUKTI_COLUMNS_NO_BLOB}`,
      [
        kdPerjalanan,
        kdbukti,
        sub,
        namaPenginapan,
        nomorKamar,
        latitude,
        longitude,
        req.file.size,
        req.file.mimetype || 'image/jpeg',
        req.file.buffer,
        usernameLogin
      ]
    );

    const updatedAktif = await buildJadwalAktifObject(usernameLogin);

    res.status(201).json({
      success: true,
      message: 'Bukti penginapan berhasil disimpan ke PostgreSQL.',
      data: {
        ...formatBuktiRow(insertRes.rows[0], req),
        ringkasan: updatedAktif ? updatedAktif.ringkasan : { datang: 0, pulang: 0, penginapan: 1 },
        berikutnya: updatedAktif ? updatedAktif.berikutnya : null,
      },
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.get('/bukti', auth, async (req, res) => {
  try {
    const usernameLogin = req.user.username;
    // BUKTI ISOLASI: Menarik data HANYA milik usernameLogin
    const { rows } = await db.query(`SELECT ${BUKTI_COLUMNS_NO_BLOB} FROM bukti WHERE username = $1 ORDER BY id DESC`, [usernameLogin]);
    const data = rows.map((b) => formatBuktiRow(b, req));
    res.json({ success: true, data });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

// ---- E. Riwayat & Tampilan Gambar ----
router.get('/riwayat', auth, async (req, res) => {
  try {
    const usernameLogin = req.user.username;
    const aktif = await buildJadwalAktifObject(usernameLogin);
    
    // BUKTI ISOLASI: Menarik data timeline HANYA milik usernameLogin
    const query = aktif
      ? `SELECT ${BUKTI_COLUMNS_NO_BLOB} FROM bukti WHERE kdbukti = $1 AND username = $2 ORDER BY id DESC`
      : `SELECT ${BUKTI_COLUMNS_NO_BLOB} FROM bukti WHERE username = $1 ORDER BY id DESC`;
    const params = aktif ? [aktif.kdbukti, usernameLogin] : [usernameLogin];
    const { rows } = await db.query(query, params);

    const timeline = rows.map((b) => formatBuktiRow(b, req));

    res.json({
      success: true,
      data: {
        perjalanan: aktif,
        timeline: timeline,
      },
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.get('/riwayat/:kdbukti/:sub/foto', async (req, res) => {
  try {
    const { kdbukti, sub } = req.params;
    const { rows } = await db.query(
      'SELECT foto_mimetype, foto_buffer FROM bukti WHERE kdbukti = $1 AND sub = $2',
      [kdbukti, String(sub)]
    );
    const row = rows[0];
    if (!row || !row.foto_buffer) {
      return res.status(404).send('Foto tidak ditemukan.');
    }
    res.setHeader('Content-Type', row.foto_mimetype || 'image/jpeg');
    res.send(row.foto_buffer);
  } catch (err) {
    res.status(500).send('Gagal memuat foto.');
  }
});

router.delete('/riwayat/:kdbukti/:sub', auth, async (req, res) => {
  try {
    const { kdbukti, sub } = req.params;
    const usernameLogin = req.user.username;
    
    // BUKTI ISOLASI: Penghapusan hanya bisa dilakukan jika data milik pengguna itu sendiri
    const { rowCount } = await db.query(
      'DELETE FROM bukti WHERE kdbukti = $1 AND sub = $2 AND username = $3',
      [kdbukti, String(sub), usernameLogin]
    );
    if (rowCount === 0) {
      return res.status(404).json({ success: false, message: 'Bukti tidak ditemukan atau bukan milik Anda.' });
    }
    res.json({ success: true, message: 'Bukti perjalanan dinas berhasil dihapus dari PostgreSQL.' });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

app.use('/api/v1', router);

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server & Database jalan di http://localhost:${PORT}/api/v1`);
});
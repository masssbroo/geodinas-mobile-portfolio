-- Skema Basis Data Peladen Mandiri (Mock API) GeoDinas Mobile
-- Database: geodinas_db (PostgreSQL)

CREATE TABLE IF NOT EXISTS users (
    username VARCHAR(50) PRIMARY KEY,
    password VARCHAR(255) NOT NULL,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(20) DEFAULT 'pegawai'
);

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

CREATE TABLE IF NOT EXISTS bukti (
    id SERIAL PRIMARY KEY,
    kd_perjalanan INTEGER REFERENCES jadwal(kd_perjalanan) ON DELETE CASCADE,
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

-- Data uji fiktif (sanitized dummy data)
INSERT INTO users (username, password, name, type)
VALUES
    ('demo_pegawai', 'demo1234', 'Analis Demo Lapangan', 'pegawai'),
    ('demo_rekan', 'demo1234', 'Rekan Dinas Demo', 'pegawai')
ON CONFLICT (username) DO NOTHING;

INSERT INTO jadwal (
    kd_perjalanan, kd_jadwal, nama_kegiatan, tujuan,
    tanggal_mulai, tanggal_selesai, tanggal_mulai_label, tanggal_selesai_label,
    lama_hari, status, dapat_dibuat_bukti, is_aktif, username_pegawai
) VALUES (
    71710, 36368,
    'Verifikasi Lapangan Koperasi Mitra Sejahtera',
    'Bandung, Jawa Barat',
    '2026-10-27', '2026-10-31',
    '27 Okt 2026', '31 Okt 2026',
    5, 1, TRUE, 0, 'demo_pegawai'
) ON CONFLICT (kd_perjalanan) DO NOTHING;

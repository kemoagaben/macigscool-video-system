-- ============================================
-- MACIGSCOOL ADAPTİF VİDEO SİSTEMİ
-- Supabase PostgreSQL Schema
-- Versiyon: 1.0.0
-- ============================================

-- UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- 1. TEMEL TABLOLAR
-- ============================================

-- Öğrenciler
CREATE TABLE students (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  name text NOT NULL,
  email text UNIQUE NOT NULL,
  password_hash text NOT NULL,
  age integer CHECK (age >= 10 AND age <= 100),
  exam_type text CHECK (exam_type IN ('YKS', 'KPSS', 'ALES', 'DGS', 'KPSS_ÖABT', 'LGS')),
  learning_style text CHECK (learning_style IN ('gorsel', 'isitsel', 'kinestetik', 'okuma_yazma')),
  target_score integer,
  avatar_preference text DEFAULT 'turk_kadin_ogretmen',
  notification_preferences jsonb DEFAULT '{"email": true, "push": true, "sms": false}'::jsonb,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  last_login timestamptz,
  is_active boolean DEFAULT true,
  subscription_tier text DEFAULT 'free' CHECK (subscription_tier IN ('free', 'basic', 'premium', 'enterprise'))
);

-- İndeksler
CREATE INDEX idx_students_email ON students(email);
CREATE INDEX idx_students_exam_type ON students(exam_type);
CREATE INDEX idx_students_active ON students(is_active);

-- ============================================

-- Konular
CREATE TABLE topics (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  name text NOT NULL,
  slug text UNIQUE NOT NULL,
  category text NOT NULL, -- 'Matematik', 'Fizik', 'Kimya', etc.
  subject text, -- 'Geometri', 'Türev', etc.
  difficulty text CHECK (difficulty IN ('temel', 'orta', 'ileri')),
  exam_types text[] DEFAULT ARRAY['YKS'], -- Bu konu hangi sınavlarda çıkıyor
  description text,
  prerequisite_topics uuid[], -- Önkoşul konular
  estimated_study_time integer, -- dakika cinsinden
  question_count integer DEFAULT 0, -- Sistemdeki toplam soru sayısı
  metadata jsonb,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_topics_category ON topics(category);
CREATE INDEX idx_topics_slug ON topics(slug);
CREATE INDEX idx_topics_exam_types ON topics USING GIN (exam_types);

-- ============================================

-- Alt Konular (Subtopics)
CREATE TABLE subtopics (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  topic_id uuid REFERENCES topics(id) ON DELETE CASCADE,
  name text NOT NULL,
  slug text NOT NULL,
  order_index integer DEFAULT 0,
  description text,
  common_mistakes text[], -- Yaygın hatalar
  key_formulas text[],
  created_at timestamptz DEFAULT now(),
  UNIQUE(topic_id, slug)
);

CREATE INDEX idx_subtopics_topic ON subtopics(topic_id);

-- ============================================
-- 2. PERFORMANS VE ANALİTİK TABLOLAR
-- ============================================

-- Öğrenci Performansı
CREATE TABLE student_performance (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id uuid REFERENCES students(id) ON DELETE CASCADE,
  topic_id uuid REFERENCES topics(id) ON DELETE SET NULL,
  quiz_id uuid, -- İleride quiz tablosu eklenirse
  quiz_score integer CHECK (quiz_score >= 0 AND quiz_score <= 100),
  correct_answers integer DEFAULT 0,
  total_questions integer DEFAULT 0,
  time_spent_seconds integer,
  weak_subtopics uuid[], -- Zayıf olduğu alt konular
  mistake_types jsonb DEFAULT '[]'::jsonb, -- [{type: 'kavram_yanlis', count: 3}]
  specific_mistakes text[], -- Somut hata açıklamaları
  completed_at timestamptz DEFAULT now(),
  created_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_performance_student ON student_performance(student_id);
CREATE INDEX idx_performance_topic ON student_performance(topic_id);
CREATE INDEX idx_performance_completed ON student_performance(completed_at DESC);
CREATE INDEX idx_performance_student_topic ON student_performance(student_id, topic_id, completed_at DESC);

-- ============================================

-- Öğrenci İstatistikleri (Özetlenmiş)
CREATE TABLE student_statistics (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id uuid REFERENCES students(id) ON DELETE CASCADE UNIQUE,
  total_study_minutes integer DEFAULT 0,
  total_videos_watched integer DEFAULT 0,
  total_quizzes_completed integer DEFAULT 0,
  average_quiz_score numeric(5,2) DEFAULT 0,
  current_streak_days integer DEFAULT 0,
  longest_streak_days integer DEFAULT 0,
  last_activity_date date,
  strong_topics uuid[], -- En iyi konular
  weak_topics uuid[], -- Zayıf konular
  learning_velocity numeric(5,2) DEFAULT 0, -- Öğrenme hızı skoru
  updated_at timestamptz DEFAULT now()
);

CREATE INDEX idx_statistics_student ON student_statistics(student_id);

-- ============================================
-- 3. VİDEO YÖNETİM TABLOLARI
-- ============================================

-- Bekleyen Videolar (Üretim Aşamasında)
CREATE TABLE pending_videos (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  video_id text UNIQUE NOT NULL, -- HeyGen/Synthesia video ID
  student_id uuid REFERENCES students(id) ON DELETE CASCADE,
  topic_id uuid REFERENCES topics(id) ON DELETE SET NULL,
  scenario jsonb NOT NULL, -- Tam senaryo JSON
  generation_params jsonb, -- Üretim parametreleri
  status text DEFAULT 'processing' CHECK (status IN ('queued', 'processing', 'rendering', 'completed', 'failed')),
  error_message text,
  api_provider text DEFAULT 'heygen' CHECK (api_provider IN ('heygen', 'synthesia', 'colossyan')),
  estimated_completion timestamptz,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_pending_videos_student ON pending_videos(student_id);
CREATE INDEX idx_pending_videos_status ON pending_videos(status);
CREATE INDEX idx_pending_videos_created ON pending_videos(created_at DESC);

-- ============================================

-- Video Kütüphanesi (Tamamlanmış Videolar)
CREATE TABLE video_library (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id uuid REFERENCES students(id) ON DELETE CASCADE,
  topic_id uuid REFERENCES topics(id) ON DELETE SET NULL,
  video_url text NOT NULL, -- S3/CloudFront URL
  video_id text, -- HeyGen/Synthesia video ID
  thumbnail_url text,
  title text NOT NULL,
  short_title text,
  scenario_metadata jsonb, -- Senaryo özet metadata
  hypnotic_scores jsonb, -- {name_count: 7, repetition: 3, suggestions: 2}
  duration_seconds integer,
  file_size_mb numeric(10,2),
  difficulty_level text CHECK (difficulty_level IN ('temel', 'orta', 'ileri')),
  target_score_increase integer,
  view_count integer DEFAULT 0,
  completion_count integer DEFAULT 0,
  average_rating numeric(3,2) DEFAULT 0,
  is_public boolean DEFAULT false, -- Diğer öğrenciler görebilir mi?
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_video_library_student ON video_library(student_id, created_at DESC);
CREATE INDEX idx_video_library_topic ON video_library(topic_id);
CREATE INDEX idx_video_library_public ON video_library(is_public) WHERE is_public = true;

-- ============================================

-- Video Analitikleri (İzleme Verileri)
CREATE TABLE video_analytics (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  video_id uuid REFERENCES video_library(id) ON DELETE CASCADE,
  student_id uuid REFERENCES students(id) ON DELETE CASCADE,
  session_id uuid DEFAULT uuid_generate_v4(), -- Her izleme oturumu
  watch_duration_seconds integer DEFAULT 0,
  watch_percentage integer CHECK (watch_percentage >= 0 AND watch_percentage <= 100),
  pause_timestamps integer[], -- [45, 120, 180] saniye cinsinden
  rewind_timestamps integer[], -- Geri sarma noktaları
  speed_changes jsonb DEFAULT '[]'::jsonb, -- [{timestamp: 60, speed: 1.5}]
  completed boolean DEFAULT false,
  quiz_taken_after boolean DEFAULT false,
  quiz_score_after integer,
  score_improvement integer, -- Video öncesi vs sonrası fark
  user_rating integer CHECK (user_rating >= 1 AND user_rating <= 5),
  feedback_text text,
  device_type text, -- 'mobile', 'tablet', 'desktop'
  watched_at timestamptz DEFAULT now(),
  created_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_analytics_video ON video_analytics(video_id);
CREATE INDEX idx_analytics_student ON video_analytics(student_id);
CREATE INDEX idx_analytics_watched ON video_analytics(watched_at DESC);

-- ============================================
-- 4. QUEUE VE JOB YÖNETİMİ
-- ============================================

-- Video Üretim Kuyruğu
CREATE TABLE video_generation_queue (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id uuid REFERENCES students(id) ON DELETE CASCADE,
  topic_id uuid REFERENCES topics(id) ON DELETE SET NULL,
  priority integer DEFAULT 5 CHECK (priority >= 1 AND priority <= 10), -- 1: düşük, 10: yüksek
  trigger_type text CHECK (trigger_type IN ('quiz_completed', 'manual', 'scheduled', 'failed_retry')),
  trigger_data jsonb,
  status text DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed', 'cancelled')),
  retry_count integer DEFAULT 0,
  max_retries integer DEFAULT 3,
  error_logs jsonb DEFAULT '[]'::jsonb,
  assigned_worker text, -- Hangi worker işliyor
  started_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_queue_status_priority ON video_generation_queue(status, priority DESC, created_at);
CREATE INDEX idx_queue_student ON video_generation_queue(student_id);

-- ============================================
-- 5. WEBHOOK VE API LOGLARI
-- ============================================

-- Webhook Olayları
CREATE TABLE webhook_events (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  event_type text NOT NULL, -- 'heygen_completed', 'heygen_failed', etc.
  provider text NOT NULL, -- 'heygen', 'synthesia'
  payload jsonb NOT NULL,
  headers jsonb,
  video_id text,
  student_id uuid,
  processed boolean DEFAULT false,
  processing_error text,
  received_at timestamptz DEFAULT now(),
  processed_at timestamptz
);

-- İndeksler
CREATE INDEX idx_webhook_events_type ON webhook_events(event_type);
CREATE INDEX idx_webhook_events_processed ON webhook_events(processed);
CREATE INDEX idx_webhook_events_received ON webhook_events(received_at DESC);

-- ============================================

-- API Kullanım Logları
CREATE TABLE api_usage_logs (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  provider text NOT NULL, -- 'openai', 'heygen', 'synthesia'
  endpoint text,
  request_type text, -- 'scenario_generation', 'video_generation'
  student_id uuid,
  request_payload jsonb,
  response_status integer,
  response_body jsonb,
  cost_usd numeric(10,4), -- API maliyeti
  duration_ms integer, -- İstek süresi
  created_at timestamptz DEFAULT now()
);

-- İndeksler
CREATE INDEX idx_api_logs_provider ON api_usage_logs(provider, created_at DESC);
CREATE INDEX idx_api_logs_cost ON api_usage_logs(cost_usd);

-- ============================================
-- 6. TRİGGERLAR VE FONKSİYONLAR
-- ============================================

-- Updated_at otomatik güncellemesi
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Tüm tablolara updated_at trigger ekle
CREATE TRIGGER update_students_updated_at BEFORE UPDATE ON students
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_topics_updated_at BEFORE UPDATE ON topics
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_video_library_updated_at BEFORE UPDATE ON video_library
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_pending_videos_updated_at BEFORE UPDATE ON pending_videos
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_student_statistics_updated_at BEFORE UPDATE ON student_statistics
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================

-- Performans sonrası istatistik güncelleme
CREATE OR REPLACE FUNCTION update_student_statistics_after_performance()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO student_statistics (student_id, total_quizzes_completed, last_activity_date)
  VALUES (NEW.student_id, 1, CURRENT_DATE)
  ON CONFLICT (student_id)
  DO UPDATE SET
    total_quizzes_completed = student_statistics.total_quizzes_completed + 1,
    last_activity_date = CURRENT_DATE,
    average_quiz_score = (
      SELECT AVG(quiz_score) 
      FROM student_performance 
      WHERE student_id = NEW.student_id
    );
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_statistics_after_performance
AFTER INSERT ON student_performance
FOR EACH ROW EXECUTE FUNCTION update_student_statistics_after_performance();

-- ============================================

-- Video izlenince analytics güncelleme
CREATE OR REPLACE FUNCTION update_video_stats_after_watch()
RETURNS TRIGGER AS $$
BEGIN
  -- Video view count artır
  UPDATE video_library
  SET view_count = view_count + 1,
      completion_count = CASE WHEN NEW.completed THEN completion_count + 1 ELSE completion_count END
  WHERE id = NEW.video_id;
  
  -- Öğrenci istatistiklerini güncelle
  UPDATE student_statistics
  SET total_videos_watched = total_videos_watched + 1,
      total_study_minutes = total_study_minutes + (NEW.watch_duration_seconds / 60)
  WHERE student_id = NEW.student_id;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_video_stats
AFTER INSERT ON video_analytics
FOR EACH ROW EXECUTE FUNCTION update_video_stats_after_watch();

-- ============================================
-- 7. ROW LEVEL SECURITY (RLS)
-- ============================================

-- RLS'i etkinleştir
ALTER TABLE students ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_performance ENABLE ROW LEVEL SECURITY;
ALTER TABLE video_library ENABLE ROW LEVEL SECURITY;
ALTER TABLE video_analytics ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_statistics ENABLE ROW LEVEL SECURITY;

-- Öğrenciler sadece kendi verilerini görebilir
CREATE POLICY "Students can view own data"
  ON students FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "Students can update own data"
  ON students FOR UPDATE
  USING (auth.uid() = id);

-- Performans verileri
CREATE POLICY "Students see own performance"
  ON student_performance FOR SELECT
  USING (auth.uid() = student_id);

CREATE POLICY "Students insert own performance"
  ON student_performance FOR INSERT
  WITH CHECK (auth.uid() = student_id);

-- Video kütüphanesi
CREATE POLICY "Students see own videos"
  ON video_library FOR SELECT
  USING (auth.uid() = student_id OR is_public = true);

-- Video analytics
CREATE POLICY "Students see own analytics"
  ON video_analytics FOR SELECT
  USING (auth.uid() = student_id);

CREATE POLICY "Students insert own analytics"
  ON video_analytics FOR INSERT
  WITH CHECK (auth.uid() = student_id);

-- İstatistikler
CREATE POLICY "Students see own statistics"
  ON student_statistics FOR SELECT
  USING (auth.uid() = student_id);

-- ============================================
-- 8. VIEWS (Raporlama için)
-- ============================================

-- Öğrenci özet raporu
CREATE OR REPLACE VIEW student_dashboard_summary AS
SELECT 
  s.id,
  s.name,
  s.exam_type,
  st.total_study_minutes,
  st.total_videos_watched,
  st.total_quizzes_completed,
  st.average_quiz_score,
  st.current_streak_days,
  (SELECT COUNT(*) FROM video_library WHERE student_id = s.id) as total_personal_videos,
  (SELECT AVG(quiz_score) FROM student_performance WHERE student_id = s.id AND completed_at > NOW() - INTERVAL '7 days') as last_week_avg_score,
  (SELECT AVG(quiz_score) FROM student_performance WHERE student_id = s.id AND completed_at > NOW() - INTERVAL '30 days') as last_month_avg_score
FROM students s
LEFT JOIN student_statistics st ON s.id = st.student_id;

-- ============================================

-- Popüler konular
CREATE OR REPLACE VIEW popular_topics AS
SELECT 
  t.id,
  t.name,
  t.category,
  COUNT(DISTINCT sp.student_id) as unique_students,
  COUNT(sp.id) as total_attempts,
  AVG(sp.quiz_score) as average_score,
  COUNT(vl.id) as total_videos_created
FROM topics t
LEFT JOIN student_performance sp ON t.id = sp.topic_id
LEFT JOIN video_library vl ON t.id = vl.topic_id
GROUP BY t.id, t.name, t.category
ORDER BY unique_students DESC;

-- ============================================

-- Video performans raporu
CREATE OR REPLACE VIEW video_performance_report AS
SELECT 
  vl.id,
  vl.title,
  vl.student_id,
  s.name as student_name,
  vl.topic_id,
  t.name as topic_name,
  vl.duration_seconds,
  vl.view_count,
  vl.completion_count,
  vl.average_rating,
  AVG(va.watch_percentage) as avg_watch_percentage,
  COUNT(va.id) as total_watch_sessions,
  AVG(va.score_improvement) as avg_score_improvement
FROM video_library vl
LEFT JOIN students s ON vl.student_id = s.id
LEFT JOIN topics t ON vl.topic_id = t.id
LEFT JOIN video_analytics va ON vl.id = va.video_id
GROUP BY vl.id, vl.title, vl.student_id, s.name, vl.topic_id, t.name, vl.duration_seconds, vl.view_count, vl.completion_count, vl.average_rating;

-- ============================================
-- 9. SEED DATA (Test Verileri)
-- ============================================

-- Test öğrencisi
INSERT INTO students (name, email, password_hash, age, exam_type, learning_style)
VALUES 
  ('Ayşe Yılmaz', 'ayse@test.com', '$2b$10$test', 17, 'YKS', 'gorsel'),
  ('Mehmet Demir', 'mehmet@test.com', '$2b$10$test', 18, 'YKS', 'isitsel'),
  ('Zeynep Kaya', 'zeynep@test.com', '$2b$10$test', 16, 'LGS', 'kinestetik');

-- Test konuları
INSERT INTO topics (name, slug, category, subject, difficulty, exam_types)
VALUES 
  ('Alan Hesaplama', 'alan-hesaplama', 'Matematik', 'Geometri', 'temel', ARRAY['YKS', 'LGS']),
  ('Türev', 'turev', 'Matematik', 'Analiz', 'orta', ARRAY['YKS']),
  ('Hareket', 'hareket', 'Fizik', 'Kinematik', 'temel', ARRAY['YKS', 'LGS']),
  ('Asit-Baz', 'asit-baz', 'Kimya', 'Genel Kimya', 'orta', ARRAY['YKS']);

-- ============================================
-- KURULUM TAMAMLANDI
-- ============================================

-- Veritabanı versiyonu
CREATE TABLE schema_version (
  version text PRIMARY KEY,
  applied_at timestamptz DEFAULT now()
);

INSERT INTO schema_version (version) VALUES ('1.0.0');

-- İstatistikler
SELECT 'Database schema created successfully!' as message;
SELECT COUNT(*) as total_tables FROM information_schema.tables WHERE table_schema = 'public';

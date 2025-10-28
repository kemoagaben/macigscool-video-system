# MACIGSCOOL ADAPTİF VİDEO SİSTEMİ - KURULUM REHBERİ

## 📋 İÇİNDEKİLER

1. [Sistem Gereksinimlerine](#sistem-gereksinimleri)
2. [Hızlı Başlangıç](#hızlı-başlangıç)
3. [Detaylı Kurulum](#detaylı-kurulum)
4. [API Kullanımı](#api-kullanımı)
5. [Make.com Workflow](#makecom-workflow)
6. [Test ve Doğrulama](#test-ve-doğrulama)
7. [Production Deployment](#production-deployment)
8. [Maliyet Optimizasyonu](#maliyet-optimizasyonu)

---

## 🔧 Sistem Gereksinimleri

### Minimum
- **CPU**: 2 core
- **RAM**: 4GB
- **Disk**: 20GB
- **Python**: 3.10+
- **PostgreSQL**: 14+ (Supabase)

### Önerilen (Production)
- **CPU**: 4+ core
- **RAM**: 8GB+
- **Disk**: 100GB SSD
- **CDN**: CloudFront/CloudFlare

### Gerekli Hesaplar
1. ✅ **Supabase** (ücretsiz plan yeterli başlangıç için)
2. ✅ **OpenAI** ($20 minimum credit)
3. ✅ **HeyGen** (Scale plan $99/ay)
4. ✅ **AWS** (S3 + CloudFront)
5. ⚠️ **Make.com** (opsiyonel, kodsuz otomasyon için)

---

## 🚀 Hızlı Başlangıç (5 Dakika)

### 1. Repository İndir
```bash
git clone https://github.com/macigscool/video-system.git
cd video-system
```

### 2. Environment Değişkenlerini Ayarla
```bash
cp config/.env.example .env
nano .env  # API keylerini gir
```

### 3. Supabase Database Kur
```bash
# Supabase SQL Editor'de çalıştır
psql -h db.xxx.supabase.co -U postgres -d postgres -f database/schema.sql
```

### 4. Backend Başlat
```bash
cd backend
pip install -r requirements.txt
uvicorn main:app --reload
```

### 5. İlk Test
```bash
curl http://localhost:8000/health
```

**✅ Başarılı!** API çalışıyor.

---

## 📖 Detaylı Kurulum

### Adım 1: Supabase Projesi Oluştur

1. [supabase.com](https://supabase.com) → Sign up
2. New Project oluştur
   - **Project name**: macigscool-videos
   - **Database Password**: Güçlü parola seç (kaydet!)
   - **Region**: Europe West (Frankfurt) önerilir
3. Project Settings → API → Keys al:
   - `anon` key
   - `service_role` key (GİZLİ!)
   - Project URL

4. SQL Editor'de schema'yı çalıştır:
```sql
-- database/schema.sql dosyasının içeriğini yapıştır
```

5. Authentication → Disable email verification (test için)

### Adım 2: OpenAI API

1. [platform.openai.com](https://platform.openai.com) → Login
2. API Keys → Create new secret key
3. En az $20 credit yükle
4. Usage limits ayarla: $100/ay (güvenlik için)

### Adım 3: HeyGen Hesap

1. [heygen.com](https://heygen.com) → Sign up
2. Scale Plan ($99/ay) seç
   - 660 kredi/ay
   - API access
   - Unlimited video count
3. API → Generate API Key
4. Avatar ID'leri test et:
   ```bash
   curl -X GET https://api.heygen.com/v1/avatar.list \
     -H "X-Api-Key: YOUR_KEY"
   ```

### Adım 4: AWS S3 Kurulumu

#### S3 Bucket Oluştur
```bash
aws s3api create-bucket \
  --bucket macigscool-videos \
  --region eu-central-1 \
  --create-bucket-configuration LocationConstraint=eu-central-1
```

#### Bucket Policy (Public Read)
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "PublicReadGetObject",
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::macigscool-videos/*"
  }]
}
```

#### IAM User Oluştur
1. IAM → Users → Add user
2. User name: `macigscool-api`
3. Attach policy: `AmazonS3FullAccess`
4. Create access key → Save!

#### CloudFront Distribution (Opsiyonel ama önerilir)
- Origin: `macigscool-videos.s3.amazonaws.com`
- Price class: Europe
- Cache TTL: 86400 (1 gün)

### Adım 5: Backend Kurulumu

#### Virtual Environment
```bash
cd backend
python3 -m venv venv
source venv/bin/activate  # Linux/Mac
# venv\Scripts\activate  # Windows
```

#### Dependencies
```bash
pip install --upgrade pip
pip install -r requirements.txt
```

#### Environment Variables
`.env` dosyasını doldur (tüm API keyleri)

#### Test Başlatma
```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

Tarayıcıda aç: http://localhost:8000/docs (Swagger UI)

---

## 🔌 API Kullanımı

### 1. Quiz Tamamlama (Video Tetikleyici)

**Endpoint**: `POST /api/quiz-completed`

**Örnek Request**:
```json
{
  "student_id": "550e8400-e29b-41d4-a716-446655440000",
  "topic_id": "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
  "quiz_score": 52,
  "correct_answers": 13,
  "total_questions": 25,
  "time_spent_seconds": 1200,
  "mistakes": [
    {
      "question_id": "q1",
      "type": "kavram_yanlis",
      "description": "Dikdörtgen alanında çevre formülü kullandı"
    }
  ]
}
```

**Response**:
```json
{
  "status": "success",
  "message": "Quiz kaydedildi, video hazırlanıyor",
  "student_id": "550e8400-e29b-41d4-a716-446655440000",
  "topic_id": "6ba7b810-9dad-11d1-80b4-00c04fd430c8"
}
```

**Ne Olur?**
1. Performans DB'ye kaydedilir
2. Video üretim kuyruğuna eklenir
3. Background task başlar:
   - GPT-4 senaryosu üretir (~30sn)
   - HeyGen video üretir (~5dk)
   - S3'e yükler
   - Öğrenciye bildirim gönderir

### 2. Öğrenci Videoları Listele

**Endpoint**: `GET /api/students/{student_id}/videos`

**Örnek**:
```bash
curl http://localhost:8000/api/students/550e8400-e29b-41d4-a716-446655440000/videos
```

**Response**:
```json
{
  "student_id": "550e8400-e29b-41d4-a716-446655440000",
  "total": 12,
  "videos": [
    {
      "id": "vid-123",
      "title": "Ayşe İçin: Geometri Alan Hesaplama - Kişisel Ders #3",
      "video_url": "https://cdn.macigscool.com/videos/vid-123.mp4",
      "duration_seconds": 180,
      "created_at": "2025-10-28T10:30:00Z",
      "view_count": 5,
      "topics": {
        "name": "Alan Hesaplama",
        "category": "Matematik"
      }
    }
  ]
}
```

### 3. Dashboard İstatistikleri

**Endpoint**: `GET /api/students/{student_id}/dashboard`

**Response**:
```json
{
  "student_id": "550e8400-e29b-41d4-a716-446655440000",
  "statistics": {
    "total_study_minutes": 450,
    "total_videos_watched": 12,
    "total_quizzes_completed": 28,
    "average_quiz_score": 67.5,
    "current_streak_days": 7
  },
  "recent_videos": [...],
  "recent_performance": [...]
}
```

---

## 🔄 Make.com Workflow (Kodsuz Alternatif)

### Senaryo 1: Quiz → Video (Tam Otomatik)

#### Modüller:

**1. Webhook (Trigger)**
- URL: `https://hook.eu1.make.com/xxxxx`
- Method: POST
- Test data gönder

**2. Supabase: Get Performance History**
- Table: `student_performance`
- Filter: `student_id` = `{{1.student_id}}`
- Limit: 5
- Order: `completed_at DESC`

**3. Tools: Array Aggregator**
- Source: Module 2
- Target: `quiz_score`
- Formula: `avg`
- Output: `{{average_score}}`

**4. OpenAI: Create Completion**
- Model: `gpt-4-turbo-preview`
- System prompt: [master_scenario_prompt.md içeriği]
- User message:
```json
{
  "ogrenci": {
    "ad": "{{student_name}}",
    ...
  },
  "performans": {
    "ortalama_skor": "{{3.average_score}}",
    ...
  }
}
```

**5. JSON: Parse**
- JSON string: `{{4.choices[].message.content}}`

**6. HeyGen: Create Video**
- HTTP POST
- URL: `https://api.heygen.com/v2/video/generate`
- Headers:
  - `X-Api-Key`: `YOUR_KEY`
- Body:
```json
{
  "video_inputs": [{
    "character": {"avatar_id": "Kristin_public_3"},
    "voice": {
      "input_text": "{{5.senaryo[].konusma_metni}}",
      "voice_id": "tr-TR-AhmetNeural"
    }
  }]
}
```

**7. Supabase: Insert Pending Video**
- Table: `pending_videos`
- Data:
```json
{
  "video_id": "{{6.data.video_id}}",
  "student_id": "{{1.student_id}}",
  "scenario": "{{5}}"
}
```

**8. Delay** (5 dakika)
- Wait: 300 seconds

**9. HeyGen: Check Status** (Loop)
- HTTP GET
- URL: `https://api.heygen.com/v1/video_status.get?video_id={{6.data.video_id}}`

**10. Router**
- Route 1 (Status = completed):
  - AWS S3: Upload File
  - Supabase: Insert Video Library
  - SendGrid: Send Email
- Route 2 (Status = failed):
  - Supabase: Update Error
  - Slack: Send Alert

### Maliyet (Make.com)

- Free plan: 1.000 operasyon/ay
- Core plan: $9/ay → 10.000 operasyon
- Pro plan: $16/ay → 10.000 operasyon + premium apps

**1 video = ~15 operasyon**
→ Free plan: ~66 video/ay
→ Core plan: ~666 video/ay

---

## ✅ Test ve Doğrulama

### Unit Tests

```bash
cd backend
pytest tests/ -v
```

### Integration Test

```bash
# Test öğrencisi oluştur
python tests/create_test_student.py

# Quiz simülasyonu
python tests/simulate_quiz.py \
  --student-id=test-student-id \
  --topic-id=geometri-alan \
  --score=52

# Video üretimini izle
python tests/monitor_video_generation.py --video-id=xxx
```

### Performance Test (Yük Testi)

```bash
pip install locust

locust -f tests/load_test.py --host=http://localhost:8000
```

Tarayıcıda aç: http://localhost:8089
- Users: 50
- Spawn rate: 10/s
- Duration: 5 minutes

**Beklenen Metrikler:**
- Response time (p95): <500ms
- Error rate: <1%
- Throughput: 100+ req/s

---

## 🚢 Production Deployment

### Docker Deployment

```bash
# Build
docker-compose build

# Start
docker-compose up -d

# Logs
docker-compose logs -f api

# Scale workers
docker-compose up -d --scale worker=3
```

### Cloud Deployment Options

#### 1. AWS (ECS Fargate)
```bash
# ECR'ye push
aws ecr create-repository --repository-name macigscool-api
docker tag macigscool-api:latest 123456789.dkr.ecr.eu-central-1.amazonaws.com/macigscool-api
docker push 123456789.dkr.ecr.eu-central-1.amazonaws.com/macigscool-api

# ECS task definition oluştur
# Service başlat (ALB ile)
```

**Maliyet**: ~$50-100/ay (Fargate + ALB)

#### 2. Railway.app (Kolay)
```bash
railway login
railway init
railway up
```
**Maliyet**: $5-20/ay

#### 3. Render.com
- GitHub'a push
- render.com'da connect
- Auto-deploy aktif

**Maliyet**: $7-25/ay

### SSL/HTTPS

#### Let's Encrypt (Ücretsiz)
```bash
certbot --nginx -d api.macigscool.com
```

#### CloudFlare (Proxy + CDN)
1. Domain'i CloudFlare'e ekle
2. DNS: `api` → Server IP
3. SSL/TLS: Full (strict)
4. Firewall rules ekle

---

## 💰 Maliyet Optimizasyonu

### Gerçek Maliyet Analizi

#### Senaryo: 1000 öğrenci, öğrenci başına 4 video/ay

| Hizmet | Birim | Miktar | Maliyet |
|--------|-------|--------|---------|
| **HeyGen** | $0.50/dakika | 12.000dk | $6.000 |
| **OpenAI GPT-4** | $0.02/1K token | 4000 senaryo | $1.200 |
| **AWS S3** | $0.023/GB | 100GB | $2.30 |
| **AWS CloudFront** | $0.085/GB | 1TB transfer | $85 |
| **Supabase** | Pro plan | 1 proje | $25 |
| **Backend Hosting** | Railway/Render | 1 instance | $20 |
| **Make.com** | Pro plan | (opsiyonel) | $16 |
| **TOPLAM** | | | **$7.348** |
| **Öğrenci başına** | | | **$7.35** |

### Optimizasyon Stratejileri

#### 1. Video Süresini Optimize Et
```python
# Performansa göre süre ayarla
if avg_score < 50:
    duration = 180  # 3 dakika
elif avg_score < 75:
    duration = 300  # 5 dakika
else:
    duration = 240  # 4 dakika
```
**Tasarruf**: %20-30

#### 2. Batch Video Üretimi
```python
# Gece saatlerinde toplu üretim
if current_hour between 02:00-06:00:
    priority = 10  # High priority, daha ucuz slot
```
**Tasarruf**: Potansiyel API discounts

#### 3. Video Reuse
```python
# Benzer profilli öğrenciler için aynı videoyu kullan
if similarity_score > 0.85:
    return cached_video
```
**Tasarruf**: %40-60 (etik sınırlar dahilinde)

#### 4. Alternatif Providers
- **HeyGen yerine D-ID**: $5.90/ay (düşük hacim için)
- **OpenAI yerine Claude**: Benzer kalite, bazen daha ucuz
- **S3 yerine Bunny CDN**: %50 daha ucuz

### Fiyatlandırma Modeli

**Öğrenci Abonelik Planları:**
- **Free**: 2 video/ay → $0
- **Basic**: 10 video/ay → $9.90
- **Premium**: Sınırsız → $29.90
- **Enterprise**: Toplu lisans → Custom

**Break-even Analizi:**
- Maliyet: $7.35/öğrenci
- Fiyat (Premium): $29.90
- Kar marjı: $22.55 (%75)
- Break-even: 326 ödeyenöğrenci

---

## 🔍 İzleme ve Debugging

### Logging

```python
from loguru import logger

logger.add("logs/app.log", rotation="500 MB")
logger.info(f"Video üretimi başladı: {video_id}")
```

### Sentry (Error Tracking)

```python
import sentry_sdk

sentry_sdk.init(
    dsn=os.getenv("SENTRY_DSN"),
    traces_sample_rate=1.0
)
```

### Metrikler (Prometheus + Grafana)

**Önemli Metrikler:**
- Video üretim süresi (p50, p95, p99)
- API response time
- Hata oranı
- Maliyet/öğrenci
- Öğrenci engagement (video tamamlama %)

---

## 📞 Destek ve İletişim

- **Dokümantasyon**: https://docs.macigscool.com
- **GitHub Issues**: https://github.com/macigscool/video-system/issues
- **Discord Community**: https://discord.gg/macigscool
- **Email**: support@macigscool.com

---

## 📄 Lisans

MIT License - Ticari kullanım için uygun

---

**Kurulum başarılı! 🎉**

İlk videonuzu oluşturmak için `/api/quiz-completed` endpoint'ine test isteği gönderin.

# 🎓 MACIGSCOOL - Adaptif Sınav Hazırlık Video Platformu

<div align="center">

![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)
![Python](https://img.shields.io/badge/python-3.10+-green.svg)
![License](https://img.shields.io/badge/license-MIT-orange.svg)
![Status](https://img.shields.io/badge/status-production_ready-success.svg)

**Yapay zeka destekli, öğrenci performansına göre kişiselleştirilmiş, hipnotik öğretim teknikleriyle hazırlanmış sınav hazırlık videoları üreten tam otomatik platform.**

[Demo](#demo) • [Kurulum](#kurulum) • [Dokümantasyon](#dokümantasyon) • [API](#api) • [Katkıda Bulun](#katkıda-bulun)

</div>

---

## 🌟 Özellikler

### 🤖 Yapay Zeka Destekli
- **GPT-4 Turbo** ile hipnotik öğretim senaryoları
- **HeyGen/Synthesia** ile ultra-gerçekçi avatar videoları
- **Performans bazlı adaptasyon** - her öğrenci için özel

### 🎯 Kişiselleştirme
- Öğrencinin adıyla hitap (5-7 kez tekrar)
- Zayıf konulara odaklanma (%40 fazla süre)
- Geçmiş hataları direkt referans gösterme
- Öğrenme stiline göre adaptasyon (görsel/işitsel/kinestetik)

### 🧠 Hipnotik Öğretim Teknikleri
- **3x Tekrar Kuralı**: Her kavram 3 farklı şekilde
- **Ritmik Dil**: 8-10 kelimelik cümle kalıpları
- **Telkin Yerleştirme**: "Sen başarabilirsin" varyasyonları
- **Absürt Benzetmeler**: Hafızada yer açmak için

### ⚡ Tam Otomatik İş Akışı
```
Quiz Tamamlandı → Performans Analizi → Senaryo Üretimi → 
Video Render → S3 Yükleme → Bildirim Gönderme
```
**Toplam süre**: ~5-7 dakika

### 📊 Kapsamlı Analytics
- Video izleme metrikleri (tamamlama %, pause noktaları)
- Skor geliştirme takibi
- Öğrenci engagement raporları
- Maliyet analizi

---

## 🚀 Hızlı Başlangıç

### Gereksinimler
- Python 3.10+
- Supabase hesabı
- OpenAI API key ($20 credit)
- HeyGen API key ($99/ay Scale plan)
- AWS S3 bucket

### Kurulum (5 Dakika)

```bash
# 1. Repository'yi klonla
git clone https://github.com/macigscool/video-system.git
cd macigscool-video-system

# 2. Environment değişkenlerini ayarla
cp config/.env.example .env
nano .env  # API keylerini gir

# 3. Supabase database kur
# Supabase SQL Editor'de database/schema.sql dosyasını çalıştır

# 4. Backend başlat
cd backend
pip install -r requirements.txt
uvicorn main:app --reload

# 5. Test et
python ../tests/run_tests.py
```

✅ **Başarılı!** API http://localhost:8000 adresinde çalışıyor.

---

## 📖 Sistem Mimarisi

```
┌─────────────┐
│  Öğrenci    │
│  (Quiz)     │
└──────┬──────┘
       │
       ↓
┌─────────────────────────────────────┐
│     FastAPI Backend                 │
│  - Quiz kaydetme                    │
│  - Performans analizi               │
│  - Video queue yönetimi             │
└──────┬──────────────────────────────┘
       │
       ↓
┌─────────────────────────────────────┐
│     GPT-4 Turbo                     │
│  - Senaryo üretimi                  │
│  - Hipnotik teknikler               │
│  - Kişiselleştirme                  │
└──────┬──────────────────────────────┘
       │
       ↓
┌─────────────────────────────────────┐
│     HeyGen API                      │
│  - Video rendering                  │
│  - Avatar + Türkçe TTS              │
│  - 1920x1080 HD                     │
└──────┬──────────────────────────────┘
       │
       ↓
┌─────────────────────────────────────┐
│     AWS S3 + CloudFront             │
│  - Video storage                    │
│  - CDN distribution                 │
└──────┬──────────────────────────────┘
       │
       ↓
┌─────────────────────────────────────┐
│     Supabase                        │
│  - PostgreSQL database              │
│  - Authentication                   │
│  - Real-time subscriptions          │
└──────┬──────────────────────────────┘
       │
       ↓
┌─────────────┐
│  Öğrenci    │
│  (Video)    │
└─────────────┘
```

---

## 💻 API Kullanımı

### Quiz Tamamlama (Video Tetikler)

```bash
POST /api/quiz-completed
Content-Type: application/json

{
  "student_id": "uuid",
  "topic_id": "uuid",
  "quiz_score": 52,
  "correct_answers": 13,
  "total_questions": 25,
  "time_spent_seconds": 1200,
  "mistakes": [
    {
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
  "message": "Quiz kaydedildi, video hazırlanıyor"
}
```

### Öğrenci Videoları

```bash
GET /api/students/{student_id}/videos
```

**Response**:
```json
{
  "total": 12,
  "videos": [
    {
      "id": "vid-123",
      "title": "Ayşe İçin: Geometri Alan - Ders #3",
      "video_url": "https://cdn.macigscool.com/vid-123.mp4",
      "duration_seconds": 180,
      "view_count": 5,
      "created_at": "2025-10-28T10:30:00Z"
    }
  ]
}
```

Tüm endpoint'ler için: http://localhost:8000/docs (Swagger UI)

---

## 🎬 Demo Videolar

### Örnek Senaryo Çıktısı

**Öğrenci**: Ayşe (17), YKS, Ortalama skor: %48  
**Konu**: Geometri - Alan Hesaplama  
**Zayıf Konular**: Dikdörtgen alan, Üçgen alan

**Üretilen Senaryo** (ilk 30 saniye):

> *"Merhaba Ayşe! Bu video SENİN İÇİN özel olarak hazırlandı. Geometri alan hesaplama konusunda son sınavda yüzde kırksekiz aldın. Bugün seni yüzde yetmiş seviyesine çıkarıyoruz. Hazır mısın?"*
> 
> *"Ayşe, sana bir şey söyleyeyim: Alan hesaplamayı yüzde doksan öğrenci karıştırıyor. Ama bu video bittiğinde SEN o yüzde on içinde olacaksın."*

**Hipnotik Analiz**:
- İsim tekrarı: 7x ✅
- Anahtar kavram tekrarı: 3x ✅
- Telkin sayısı: 3x ✅
- Absürt benzetme: 2x ✅

---

## 💰 Maliyet Analizi

### Senaryo: 1000 öğrenci, öğrenci başına 4 video/ay

| Hizmet | Maliyet/Ay |
|--------|------------|
| HeyGen (12.000 dakika) | $6.000 |
| OpenAI GPT-4 (4000 senaryo) | $1.200 |
| AWS S3 + CloudFront | $87 |
| Supabase Pro | $25 |
| Backend Hosting | $20 |
| **TOPLAM** | **$7.332** |
| **Öğrenci başına** | **$7.33** |

### Kar Marjı Analizi

**Premium Abonelik**: $29.90/ay  
**Maliyet**: $7.33/öğrenci  
**Kar**: $22.57 (%75 marj)

**Break-even**: 325 ödeyici öğrenci

---

## 🔧 Yapılandırma

### Environment Variables

```bash
# Database
SUPABASE_URL=https://xxx.supabase.co
SUPABASE_SERVICE_KEY=eyJxxx...

# AI Services
OPENAI_API_KEY=sk-xxx
HEYGEN_API_KEY=xxx

# AWS
AWS_ACCESS_KEY_ID=AKIA...
AWS_SECRET_ACCESS_KEY=xxx
AWS_S3_BUCKET=macigscool-videos
AWS_REGION=eu-central-1

# Optional
SENTRY_DSN=https://xxx@sentry.io/xxx
```

---

## 📚 Dokümantasyon

- **[Kurulum Rehberi](docs/SETUP_GUIDE.md)** - Detaylı kurulum adımları
- **[API Dokümantasyonu](http://localhost:8000/docs)** - Swagger UI
- **[Database Schema](database/schema.sql)** - PostgreSQL şema
- **[Prompt Sistemi](prompts/master_scenario_prompt.md)** - GPT-4 prompt

---

## 🧪 Test

### Unit Tests
```bash
pytest tests/ -v
```

### Integration Test
```bash
python tests/run_tests.py
```

### Load Test
```bash
locust -f tests/load_test.py --host=http://localhost:8000
```

---

## 🚢 Production Deployment

### Docker
```bash
docker-compose up -d
```

### Railway.app
```bash
railway login
railway init
railway up
```

### AWS ECS Fargate
```bash
# ECR'ye push
docker tag macigscool-api:latest xxx.dkr.ecr.eu-central-1.amazonaws.com/macigscool-api
docker push xxx.dkr.ecr.eu-central-1.amazonaws.com/macigscool-api

# ECS service oluştur
aws ecs create-service ...
```

---

## 🤝 Katkıda Bulun

Katkılarınızı bekliyoruz!

1. Fork edin
2. Feature branch oluşturun (`git checkout -b feature/amazing`)
3. Commit edin (`git commit -m 'feat: Add amazing feature'`)
4. Push edin (`git push origin feature/amazing`)
5. Pull Request açın

### Geliştirme Yol Haritası

- [ ] Mobil uygulama (React Native)
- [ ] Canlı avatar etkileşimi (WebRTC)
- [ ] Çoklu dil desteği (İngilizce, Arapça)
- [ ] Gamification (puan, rozet sistemi)
- [ ] AI tutor chatbot
- [ ] Video editing tool (öğrenci feedbacki ile)

---

## 📄 Lisans

MIT License - Ticari kullanım için uygun

---

## 👥 Ekip

**Macigscool AI Team**
- AI/ML Engineering
- Backend Development
- Education Technology

---

## 📞 İletişim

- **Website**: https://macigscool.com
- **Email**: info@macigscool.com
- **Twitter**: [@macigscool](https://twitter.com/macigscool)
- **Discord**: [Community](https://discord.gg/macigscool)

---

## ⭐ Yıldız Verin!

Projeyi beğendiyseniz ⭐ vermeyi unutmayın!

---

<div align="center">
  
**Yapıldı 🇹🇷 ile ❤️ tarafından Macigscool Team**

</div>

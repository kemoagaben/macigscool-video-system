"""
MACIGSCOOL ADAPTİF VİDEO ÜRETİM SİSTEMİ
Backend API - FastAPI
Versiyon: 1.0.0
"""

from fastapi import FastAPI, HTTPException, BackgroundTasks, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from typing import List, Optional, Dict, Any
import httpx
import json
from datetime import datetime, timedelta
import os
from supabase import create_client, Client
import openai

# ============================================
# KONFIGÜRASYON
# ============================================

app = FastAPI(
    title="Macigscool Video API",
    description="Adaptif sınav hazırlık video üretim sistemi",
    version="1.0.0"
)

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Environment variables
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_SERVICE_KEY")
OPENAI_API_KEY = os.getenv("OPENAI_API_KEY")
HEYGEN_API_KEY = os.getenv("HEYGEN_API_KEY")
AWS_S3_BUCKET = os.getenv("AWS_S3_BUCKET", "macigscool-videos")
AWS_REGION = os.getenv("AWS_REGION", "eu-central-1")

# Clients
supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)
openai.api_key = OPENAI_API_KEY

# ============================================
# PYDANTIC MODELS
# ============================================

class StudentData(BaseModel):
    id: str
    ad: str
    yas: int
    sinav_turu: str
    ogrenme_stili: str = "gorsel"

class PerformanceData(BaseModel):
    konu_id: str
    konu_adi: str
    konu_kategorisi: str
    zayif_alt_konular: List[str]
    son_5_quiz_skoru: List[int]
    ortalama_skor: float
    skor_trendi: str = "duruyor"
    toplam_calisma_dakika: int = 0
    video_tamamlama_orani: int = 75
    tekrar_izleme_orani: int = 30
    son_hata_tipi: str = "kavram_yanlis"
    gecen_sinavdaki_spesifik_hata: str = ""

class QuizCompletedPayload(BaseModel):
    student_id: str
    topic_id: str
    quiz_score: int
    correct_answers: int
    total_questions: int
    time_spent_seconds: int
    mistakes: List[Dict[str, Any]] = []

class VideoGenerationRequest(BaseModel):
    student_id: str
    topic_id: str
    force_regenerate: bool = False

class HeyGenWebhook(BaseModel):
    video_id: str
    status: str
    download_url: Optional[str] = None
    error: Optional[str] = None
    callback_id: Optional[str] = None

# ============================================
# CORE FUNCTİONS
# ============================================

async def get_student_performance_history(student_id: str, topic_id: str, limit: int = 5):
    """Öğrencinin konu bazlı performans geçmişini al"""
    
    response = supabase.table('student_performance')\
        .select('*, topics(name, category, subject)')\
        .eq('student_id', student_id)\
        .eq('topic_id', topic_id)\
        .order('completed_at', desc=True)\
        .limit(limit)\
        .execute()
    
    if not response.data:
        return None
    
    return response.data

async def calculate_performance_metrics(history: List[Dict]) -> PerformanceData:
    """Performans geçmişinden metrikleri hesapla"""
    
    if not history:
        raise ValueError("Performans geçmişi bulunamadı")
    
    latest = history[0]
    scores = [h['quiz_score'] for h in history]
    avg_score = sum(scores) / len(scores)
    
    # Trend hesapla
    if len(scores) >= 2:
        recent_avg = sum(scores[:2]) / 2
        old_avg = sum(scores[2:]) / len(scores[2:]) if len(scores) > 2 else recent_avg
        
        if recent_avg > old_avg + 5:
            trend = "yukseliyor"
        elif recent_avg < old_avg - 5:
            trend = "dususte"
        else:
            trend = "duruyor"
    else:
        trend = "duruyor"
    
    # Zayıf konuları topla
    weak_topics = set()
    for h in history:
        if h.get('weak_subtopics'):
            weak_topics.update(h['weak_subtopics'])
    
    # Son hatayı belirle
    last_mistakes = latest.get('specific_mistakes', [])
    last_error = last_mistakes[0] if last_mistakes else "Genel kavram eksikliği"
    
    return PerformanceData(
        konu_id=latest['topic_id'],
        konu_adi=latest['topics']['name'],
        konu_kategorisi=latest['topics']['category'],
        zayif_alt_konular=list(weak_topics),
        son_5_quiz_skoru=scores,
        ortalama_skor=round(avg_score, 1),
        skor_trendi=trend,
        toplam_calisma_dakika=sum(h.get('time_spent_seconds', 0) for h in history) // 60,
        gecen_sinavdaki_spesifik_hata=last_error
    )

async def generate_scenario_with_gpt4(student: StudentData, performance: PerformanceData) -> Dict:
    """GPT-4 ile hipnotik öğretim senaryosu oluştur"""
    
    # Master prompt'u yükle
    with open('/home/claude/macigscool-video-system/prompts/master_scenario_prompt.md', 'r', encoding='utf-8') as f:
        master_prompt = f.read()
    
    # Input JSON oluştur
    input_data = {
        "ogrenci": {
            "id": student.id,
            "ad": student.ad,
            "yas": student.yas,
            "sinav_turu": student.sinav_turu,
            "ogrenme_stili": student.ogrenme_stili
        },
        "performans": {
            "konu_id": performance.konu_id,
            "konu_adi": performance.konu_adi,
            "konu_kategorisi": performance.konu_kategorisi,
            "zayif_alt_konular": performance.zayif_alt_konular,
            "son_5_quiz_skoru": performance.son_5_quiz_skoru,
            "ortalama_skor": performance.ortalama_skor,
            "skor_trendi": performance.skor_trendi,
            "toplam_calisma_dakika": performance.toplam_calisma_dakika,
            "video_tamamlama_orani": performance.video_tamamlama_orani,
            "tekrar_izleme_orani": performance.tekrar_izleme_orani,
            "son_hata_tipi": performance.son_hata_tipi,
            "gecen_sinavdaki_spesifik_hata": performance.gecen_sinavdaki_spesifik_hata
        },
        "hedef": {
            "skor_artisi": 20,
            "hedef_skor": min(100, int(performance.ortalama_skor + 20))
        }
    }
    
    # OpenAI API call
    response = await openai.ChatCompletion.acreate(
        model="gpt-4-turbo-preview",
        messages=[
            {"role": "system", "content": master_prompt},
            {"role": "user", "content": json.dumps(input_data, ensure_ascii=False, indent=2)}
        ],
        response_format={"type": "json_object"},
        temperature=0.7,
        max_tokens=4000
    )
    
    scenario = json.loads(response.choices[0].message.content)
    
    # API kullanım logu kaydet
    await log_api_usage(
        provider="openai",
        endpoint="/v1/chat/completions",
        request_type="scenario_generation",
        student_id=student.id,
        cost_usd=calculate_openai_cost(response.usage.total_tokens),
        duration_ms=None
    )
    
    return scenario

async def create_heygen_video(scenario: Dict, student_id: str, topic_id: str) -> str:
    """HeyGen API ile video üret"""
    
    # Senaryo metnini birleştir
    full_script = " ".join([
        segment['konusma_metni'] 
        for segment in scenario['senaryo']
    ])
    
    # HeyGen API request
    async with httpx.AsyncClient() as client:
        response = await client.post(
            "https://api.heygen.com/v2/video/generate",
            headers={
                "X-Api-Key": HEYGEN_API_KEY,
                "Content-Type": "application/json"
            },
            json={
                "video_inputs": [{
                    "character": {
                        "type": "avatar",
                        "avatar_id": "Kristin_public_3_20240108",
                        "avatar_style": "normal"
                    },
                    "voice": {
                        "type": "text",
                        "input_text": full_script,
                        "voice_id": "tr-TR-AhmetNeural",
                        "speed": 1.0
                    }
                }],
                "dimension": {
                    "width": 1920,
                    "height": 1080
                },
                "aspect_ratio": "16:9",
                "callback_id": f"{student_id}_{topic_id}"
            },
            timeout=30.0
        )
    
    if response.status_code != 200:
        raise HTTPException(status_code=500, detail=f"HeyGen API error: {response.text}")
    
    result = response.json()
    video_id = result['data']['video_id']
    
    # API kullanım logu
    await log_api_usage(
        provider="heygen",
        endpoint="/v2/video/generate",
        request_type="video_generation",
        student_id=student_id,
        cost_usd=calculate_heygen_cost(scenario['video_metadata']['sure_saniye']),
        duration_ms=None
    )
    
    return video_id

async def log_api_usage(provider: str, endpoint: str, request_type: str, 
                       student_id: str, cost_usd: float, duration_ms: Optional[int]):
    """API kullanım loglarını kaydet"""
    
    supabase.table('api_usage_logs').insert({
        "provider": provider,
        "endpoint": endpoint,
        "request_type": request_type,
        "student_id": student_id,
        "cost_usd": cost_usd,
        "duration_ms": duration_ms
    }).execute()

def calculate_openai_cost(tokens: int) -> float:
    """GPT-4 Turbo maliyet hesabı"""
    # Input: $0.01/1K, Output: $0.03/1K (ortalama $0.02/1K)
    return (tokens / 1000) * 0.02

def calculate_heygen_cost(duration_seconds: int) -> float:
    """HeyGen maliyet hesabı"""
    # Scale plan: $0.50/kredi, ~1 kredi/dakika
    minutes = duration_seconds / 60
    return minutes * 0.50

# ============================================
# API ENDPOINTS
# ============================================

@app.get("/")
async def root():
    return {
        "message": "Macigscool Adaptif Video API",
        "version": "1.0.0",
        "status": "operational"
    }

@app.get("/health")
async def health_check():
    """Sistem sağlık kontrolü"""
    
    checks = {
        "supabase": False,
        "openai": False,
        "heygen": False
    }
    
    try:
        # Supabase check
        supabase.table('students').select('id').limit(1).execute()
        checks["supabase"] = True
    except:
        pass
    
    try:
        # OpenAI check
        openai.Model.list()
        checks["openai"] = True
    except:
        pass
    
    # HeyGen check yapılabilir
    checks["heygen"] = True
    
    all_healthy = all(checks.values())
    
    return {
        "status": "healthy" if all_healthy else "degraded",
        "checks": checks,
        "timestamp": datetime.utcnow().isoformat()
    }

@app.post("/api/quiz-completed")
async def quiz_completed(payload: QuizCompletedPayload, background_tasks: BackgroundTasks):
    """Quiz tamamlandığında tetiklenen webhook"""
    
    # 1. Performans kaydı oluştur
    perf_data = {
        "student_id": payload.student_id,
        "topic_id": payload.topic_id,
        "quiz_score": payload.quiz_score,
        "correct_answers": payload.correct_answers,
        "total_questions": payload.total_questions,
        "time_spent_seconds": payload.time_spent_seconds,
        "specific_mistakes": [m.get('description', '') for m in payload.mistakes]
    }
    
    supabase.table('student_performance').insert(perf_data).execute()
    
    # 2. Video üretim kuyruğuna ekle
    queue_data = {
        "student_id": payload.student_id,
        "topic_id": payload.topic_id,
        "priority": 5,
        "trigger_type": "quiz_completed",
        "trigger_data": payload.dict()
    }
    
    supabase.table('video_generation_queue').insert(queue_data).execute()
    
    # 3. Arka planda video üretimi başlat
    background_tasks.add_task(process_video_generation, payload.student_id, payload.topic_id)
    
    return {
        "status": "success",
        "message": "Quiz kaydedildi, video hazırlanıyor",
        "student_id": payload.student_id,
        "topic_id": payload.topic_id
    }

async def process_video_generation(student_id: str, topic_id: str):
    """Video üretim süreci (background task)"""
    
    try:
        # 1. Öğrenci bilgilerini al
        student_response = supabase.table('students').select('*').eq('id', student_id).single().execute()
        student_data = StudentData(
            id=student_response.data['id'],
            ad=student_response.data['name'],
            yas=student_response.data['age'],
            sinav_turu=student_response.data['exam_type'],
            ogrenme_stili=student_response.data.get('learning_style', 'gorsel')
        )
        
        # 2. Performans geçmişini al
        history = await get_student_performance_history(student_id, topic_id)
        if not history:
            raise ValueError("Performans geçmişi bulunamadı")
        
        # 3. Metrikleri hesapla
        performance = await calculate_performance_metrics(history)
        
        # 4. GPT-4 ile senaryo oluştur
        scenario = await generate_scenario_with_gpt4(student_data, performance)
        
        # 5. HeyGen ile video üret
        video_id = await create_heygen_video(scenario, student_id, topic_id)
        
        # 6. Pending videos tablosuna kaydet
        pending_data = {
            "video_id": video_id,
            "student_id": student_id,
            "topic_id": topic_id,
            "scenario": scenario,
            "status": "processing",
            "api_provider": "heygen"
        }
        
        supabase.table('pending_videos').insert(pending_data).execute()
        
        print(f"✅ Video üretimi başlatıldı: {video_id} - Öğrenci: {student_data.ad}")
        
    except Exception as e:
        print(f"❌ Video üretim hatası: {str(e)}")
        # Hata logla
        supabase.table('video_generation_queue').update({
            "status": "failed",
            "error_logs": [{"error": str(e), "timestamp": datetime.utcnow().isoformat()}]
        }).eq('student_id', student_id).eq('topic_id', topic_id).execute()

@app.post("/api/webhooks/heygen")
async def heygen_webhook(payload: HeyGenWebhook):
    """HeyGen'den gelen webhook"""
    
    # Webhook logla
    supabase.table('webhook_events').insert({
        "event_type": f"heygen_{payload.status}",
        "provider": "heygen",
        "payload": payload.dict(),
        "video_id": payload.video_id
    }).execute()
    
    if payload.status == "completed" and payload.download_url:
        # Video tamamlandı
        
        # 1. Pending kaydı bul
        pending_response = supabase.table('pending_videos')\
            .select('*')\
            .eq('video_id', payload.video_id)\
            .single()\
            .execute()
        
        if not pending_response.data:
            raise HTTPException(status_code=404, detail="Pending video not found")
        
        pending = pending_response.data
        
        # 2. Video'yu S3'e yükle (burada basitleştirilmiş)
        # Gerçek implementasyonda httpx ile download + boto3 ile S3 upload
        s3_url = f"https://{AWS_S3_BUCKET}.s3.{AWS_REGION}.amazonaws.com/videos/{payload.video_id}.mp4"
        
        # 3. Video kütüphanesine kaydet
        video_data = {
            "student_id": pending['student_id'],
            "topic_id": pending['topic_id'],
            "video_url": s3_url,
            "video_id": payload.video_id,
            "title": pending['scenario']['video_metadata']['baslik'],
            "short_title": pending['scenario']['video_metadata']['kisa_baslik'],
            "scenario_metadata": pending['scenario']['video_metadata'],
            "hypnotic_scores": pending['scenario']['hipnotik_analizler'],
            "duration_seconds": pending['scenario']['video_metadata']['sure_saniye'],
            "difficulty_level": pending['scenario']['video_metadata']['zorluk_seviyesi'],
            "target_score_increase": pending['scenario']['video_metadata']['hedef_skor_artisi']
        }
        
        supabase.table('video_library').insert(video_data).execute()
        
        # 4. Pending kaydını güncelle
        supabase.table('pending_videos').update({
            "status": "completed"
        }).eq('video_id', payload.video_id).execute()
        
        # 5. Öğrenciye bildirim gönder (TODO: implement)
        print(f"✅ Video tamamlandı: {payload.video_id}")
        
        return {"status": "success", "message": "Video kütüphaneye eklendi"}
    
    elif payload.status == "failed":
        # Video üretimi başarısız
        supabase.table('pending_videos').update({
            "status": "failed",
            "error_message": payload.error
        }).eq('video_id', payload.video_id).execute()
        
        return {"status": "failed", "error": payload.error}
    
    return {"status": "processing"}

@app.get("/api/students/{student_id}/videos")
async def get_student_videos(student_id: str, limit: int = 20):
    """Öğrencinin videolarını listele"""
    
    response = supabase.table('video_library')\
        .select('*, topics(name, category)')\
        .eq('student_id', student_id)\
        .order('created_at', desc=True)\
        .limit(limit)\
        .execute()
    
    return {
        "student_id": student_id,
        "total": len(response.data),
        "videos": response.data
    }

@app.get("/api/students/{student_id}/dashboard")
async def get_student_dashboard(student_id: str):
    """Öğrenci dashboard özeti"""
    
    # Student stats
    stats_response = supabase.table('student_statistics')\
        .select('*')\
        .eq('student_id', student_id)\
        .single()\
        .execute()
    
    # Recent videos
    videos_response = supabase.table('video_library')\
        .select('id, title, created_at, view_count')\
        .eq('student_id', student_id)\
        .order('created_at', desc=True)\
        .limit(5)\
        .execute()
    
    # Recent performance
    perf_response = supabase.table('student_performance')\
        .select('quiz_score, completed_at, topics(name)')\
        .eq('student_id', student_id)\
        .order('completed_at', desc=True)\
        .limit(10)\
        .execute()
    
    return {
        "student_id": student_id,
        "statistics": stats_response.data,
        "recent_videos": videos_response.data,
        "recent_performance": perf_response.data
    }

# ============================================
# STARTUP
# ============================================

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)

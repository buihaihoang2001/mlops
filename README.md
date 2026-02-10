# 🚀 MLOps + DevSecOps Project: Smart Bookstore

## 📌 Tổng quan dự án

**Tên dự án:** Smart Bookstore — Hệ thống bán sách online với AI gợi ý sách
**Mục tiêu học tập:** MLOps end-to-end, DevSecOps, CI/CD cho cả App và ML Model

**Ý tưởng:** Một ứng dụng bán sách có tính năng "Gợi ý sách cho bạn" dựa trên lịch sử
xem/mua của user. Model recommendation chạy nhẹ trên CPU, dùng collaborative filtering
(sklearn/surprise). Toàn bộ hệ thống được deploy trên GKE với Jenkins pipeline tích hợp
bảo mật và ML pipeline.

**Tại sao dự án này phù hợp?**
- Recommendation system đủ đơn giản để học MLOps mà không cần GPU
- Có đầy đủ: Frontend → Backend → Database → ML Model → Monitoring
- Cover cả 2 pipeline: Application CI/CD + ML CI/CD
- Dataset sẵn có (BookCrossing, Goodreads) → không mất thời gian tạo data

---

## 🏗️ Kiến trúc tổng thể

```
                        ┌─────────────────────────────┐
                        │       INTERNET / USER        │
                        └──────────────┬──────────────┘
                                       │
                        ┌──────────────▼──────────────┐
                        │   GCP Load Balancer (HTTPS)  │
                        │   + Cloud Armor (WAF/DDoS)   │
                        └──────────────┬──────────────┘
                                       │
                ┌──────────────────────────────────────────────┐
                │              GKE CLUSTER                      │
                │                                              │
                │  ┌─────────────────────────────────────┐     │
                │  │         Ingress (Nginx)              │     │
                │  └───┬─────────┬──────────┬────────────┘     │
                │      │         │          │                   │
                │  ┌───▼───┐ ┌──▼───┐  ┌───▼──────────┐       │
                │  │Frontend│ │ API  │  │   Grafana     │       │
                │  │(React) │ │Gateway│  │  Dashboard    │       │
                │  └───────┘ └──┬───┘  └───────────────┘       │
                │               │                               │
                │    ┌──────────┼──────────┬──────────┐        │
                │    │          │          │          │         │
                │ ┌──▼───┐ ┌───▼───┐ ┌────▼───┐ ┌───▼──────┐ │
                │ │ User │ │ Book  │ │ Order  │ │   ML     │ │
                │ │ Svc  │ │ Svc   │ │ Svc    │ │ Serving  │ │
                │ │(Node)│ │(Python│ │(Node)  │ │ (FastAPI)│ │
                │ └──┬───┘ └───┬───┘ └────┬───┘ └───┬──────┘ │
                │    │         │          │         │         │
                │ ┌──▼─────────▼──────────▼──┐  ┌───▼──────┐ │
                │ │      PostgreSQL           │  │  Redis   │ │
                │ │  (Users, Books, Orders)   │  │ (Cache + │ │
                │ │                           │  │ Features)│ │
                │ └───────────────────────────┘  └──────────┘ │
                │                                              │
                │  ┌──────────────────────────────────────┐   │
                │  │         MONITORING STACK              │   │
                │  │  Prometheus ──► Grafana               │   │
                │  │  + Alertmanager                       │   │
                │  │  + Custom ML Metrics Exporter         │   │
                │  └──────────────────────────────────────┘   │
                │                                              │
                └──────────────────────────────────────────────┘

                ┌──────────────────────────────────────────────┐
                │              ML PLATFORM (trên GKE)          │
                │                                              │
                │  ┌──────────┐  ┌───────────┐  ┌──────────┐  │
                │  │  MLflow   │  │ Training  │  │  Model   │  │
                │  │ (Registry │  │   Job     │  │ Serving  │  │
                │  │ +Tracking)│  │ (CronJob) │  │ (FastAPI)│  │
                │  └──────────┘  └───────────┘  └──────────┘  │
                │                                              │
                └──────────────────────────────────────────────┘

                ┌──────────────────────────────────────────────┐
                │              JENKINS (trên GKE)              │
                │                                              │
                │  Pipeline 1: App CI/CD (build → scan → deploy)│
                │  Pipeline 2: ML CI/CD (train → eval → deploy) │
                │  Pipeline 3: Infra (Terraform apply)          │
                │                                              │
                └──────────────────────────────────────────────┘
```

---

## 🧩 Chi tiết từng thành phần

### 1. Application Services

| Service | Tech Stack | Chức năng | Port |
|---------|-----------|-----------|------|
| **Frontend** | React + Nginx | UI bán sách, hiển thị gợi ý | 80 |
| **API Gateway** | Node.js (Express) | Routing, auth middleware, rate limit | 3000 |
| **User Service** | Node.js | Đăng ký, đăng nhập, JWT, profile | 3001 |
| **Book Service** | Python (FastAPI) | CRUD sách, tìm kiếm, danh mục | 8000 |
| **Order Service** | Node.js | Đặt hàng, lịch sử mua | 3002 |
| **ML Serving** | Python (FastAPI) | Serve model, trả về recommendations | 8001 |

### 2. ML/AI Component — Recommendation System

#### Model approach (đơn giản, chạy CPU)
```
Phương pháp: Collaborative Filtering
├── User-Based CF: "Users giống bạn cũng thích sách X"
├── Item-Based CF: "Ai mua sách A thường cũng mua sách B"
└── Library: scikit-surprise hoặc implicit (lightweight)

Dataset: BookCrossing Dataset (~1M ratings, ~270K books)
├── URL: https://www.kaggle.com/datasets/ruchi798/bookcrossing-dataset
├── Size: ~25MB (rất nhẹ)
└── Columns: User-ID, ISBN, Book-Rating
```

#### ML Serving Architecture
```
User request → API Gateway → ML Serving Service
                                    │
                                    ├── Load model từ MLflow Registry
                                    ├── Lấy user features từ Redis cache
                                    ├── Predict top-N recommendations
                                    ├── Log prediction (cho monitoring)
                                    └── Return results
```

### 3. Database Design

```sql
-- PostgreSQL Schema (đơn giản)

-- Users table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    name VARCHAR(100),
    created_at TIMESTAMP DEFAULT NOW()
);

-- Books table
CREATE TABLE books (
    id SERIAL PRIMARY KEY,
    isbn VARCHAR(13) UNIQUE,
    title VARCHAR(500) NOT NULL,
    author VARCHAR(300),
    category VARCHAR(100),
    description TEXT,
    price DECIMAL(10,2),
    image_url VARCHAR(500),
    created_at TIMESTAMP DEFAULT NOW()
);

-- User interactions (dùng để train model)
CREATE TABLE user_interactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    book_id INTEGER REFERENCES books(id),
    interaction_type VARCHAR(20), -- 'view', 'cart', 'purchase', 'rating'
    rating INTEGER CHECK (rating BETWEEN 1 AND 5),
    timestamp TIMESTAMP DEFAULT NOW()
);

-- Orders table
CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    total_amount DECIMAL(10,2),
    status VARCHAR(20) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT NOW()
);

-- Recommendations log (cho monitoring)
CREATE TABLE recommendation_logs (
    id SERIAL PRIMARY KEY,
    user_id INTEGER,
    recommended_book_ids INTEGER[],
    model_version VARCHAR(50),
    response_time_ms FLOAT,
    clicked_book_id INTEGER,  -- NULL nếu user không click
    timestamp TIMESTAMP DEFAULT NOW()
);
```

### 4. Monitoring Stack (Prometheus + Grafana)

#### Metrics cần thu thập:

**Application Metrics:**
| Metric | Type | Mô tả |
|--------|------|--------|
| `http_requests_total` | Counter | Tổng request theo endpoint, method, status |
| `http_request_duration_seconds` | Histogram | Latency cho mỗi endpoint |
| `active_users_total` | Gauge | Số user đang active |
| `orders_total` | Counter | Số đơn hàng |

**ML Model Metrics (QUAN TRỌNG cho MLOps):**
| Metric | Type | Mô tả |
|--------|------|--------|
| `ml_prediction_requests_total` | Counter | Tổng số lần gọi model |
| `ml_prediction_latency_seconds` | Histogram | Thời gian inference |
| `ml_model_version` | Gauge | Version model đang serve |
| `ml_recommendation_ctr` | Gauge | Click-through rate của recommendations |
| `ml_data_drift_score` | Gauge | Data drift score (PSI/KL divergence) |
| `ml_prediction_confidence` | Histogram | Distribution confidence scores |
| `ml_feature_missing_total` | Counter | Số lần thiếu features |
| `ml_model_reload_total` | Counter | Số lần reload model mới |

**Infrastructure Metrics (tự động từ Prometheus):**
- CPU, Memory, Disk usage per pod
- K8s pod health, restart counts
- Network traffic between services

#### Grafana Dashboards:
```
Dashboard 1: Application Overview
├── Request rate & error rate
├── Latency p50, p95, p99
├── Active users
└── Orders per hour

Dashboard 2: ML Model Performance ⭐
├── Prediction latency trend
├── Model version timeline
├── CTR (Click-Through Rate) trend
├── Data drift score over time
├── Feature distribution changes
├── Model accuracy (offline eval)
└── A/B test comparison (nếu có)

Dashboard 3: Infrastructure
├── Node CPU/Memory usage
├── Pod status & restarts
├── PVC usage
└── Network I/O

Dashboard 4: Security
├── Failed authentication attempts
├── Suspicious API calls
├── Vulnerability scan results
└── Falco alerts
```

---

## 🔄 ML Pipeline Chi Tiết

### MLOps Workflow tổng quan
```
┌─────────────────────────────────────────────────────────────────────┐
│                        ML LIFECYCLE                                  │
│                                                                      │
│   ┌──────────┐    ┌───────────┐    ┌──────────┐    ┌────────────┐   │
│   │   Data    │───►│  Feature   │───►│  Model   │───►│   Model    │   │
│   │Collection │    │Engineering│    │ Training │    │ Evaluation │   │
│   └──────────┘    └───────────┘    └──────────┘    └─────┬──────┘   │
│                                                          │           │
│                                                    Pass? │           │
│                                                     ┌────┴────┐      │
│                                                     │  Yes/No │      │
│                                                     └────┬────┘      │
│                                                          │           │
│   ┌──────────┐    ┌───────────┐    ┌──────────┐    ┌────▼──────┐   │
│   │   Model   │◄───│   A/B     │◄───│  Deploy  │◄───│ Registry  │   │
│   │ Monitoring│    │   Test    │    │ (Canary) │    │ (MLflow)  │   │
│   └─────┬────┘    └───────────┘    └──────────┘    └───────────┘   │
│         │                                                            │
│         │ Drift detected? ──────────► Trigger Retrain                │
│         │                                                            │
└─────────────────────────────────────────────────────────────────────┘
```

### Step-by-step ML Pipeline:

#### Step 1: Data Collection & Preparation
```python
# ml-pipeline/src/data_pipeline.py
"""
Thu thập dữ liệu từ PostgreSQL:
1. Export user_interactions table
2. Clean data (remove duplicates, handle missing)
3. Split: train (80%) / test (20%)
4. Save versioned dataset → GCS bucket
"""

import pandas as pd
from sqlalchemy import create_engine
from sklearn.model_selection import train_test_split
from google.cloud import storage

def collect_data():
    engine = create_engine(DATABASE_URL)

    # Lấy interactions data
    query = """
        SELECT user_id, book_id, rating, interaction_type, timestamp
        FROM user_interactions
        WHERE timestamp > NOW() - INTERVAL '90 days'
    """
    df = pd.read_sql(query, engine)

    # Basic cleaning
    df = df.dropna(subset=['user_id', 'book_id'])
    df = df.drop_duplicates()

    # Implicit feedback: convert interactions → ratings
    # view=1, cart=2, purchase=3, rating=actual rating
    interaction_weights = {'view': 1, 'cart': 2, 'purchase': 4}
    df['implicit_rating'] = df.apply(
        lambda row: row['rating'] if row['rating'] else
                    interaction_weights.get(row['interaction_type'], 1),
        axis=1
    )

    # Split
    train_df, test_df = train_test_split(df, test_size=0.2, random_state=42)

    # Save to GCS with versioning
    version = datetime.now().strftime('%Y%m%d_%H%M%S')
    upload_to_gcs(train_df, f'data/{version}/train.csv')
    upload_to_gcs(test_df, f'data/{version}/test.csv')

    return version, train_df.shape[0], test_df.shape[0]
```

#### Step 2: Feature Engineering
```python
# ml-pipeline/src/feature_engineering.py
"""
Tạo features cho recommendation model:
1. User features: số sách đã xem, avg rating, favorite categories
2. Item features: popularity score, avg rating
3. Interaction matrix: user-item sparse matrix
"""

from scipy.sparse import csr_matrix
import numpy as np

def build_features(train_df):
    # User-Item interaction matrix (sparse)
    users = train_df['user_id'].unique()
    items = train_df['book_id'].unique()

    user_map = {u: i for i, u in enumerate(users)}
    item_map = {b: i for i, b in enumerate(items)}

    rows = train_df['user_id'].map(user_map)
    cols = train_df['book_id'].map(item_map)
    values = train_df['implicit_rating']

    interaction_matrix = csr_matrix(
        (values, (rows, cols)),
        shape=(len(users), len(items))
    )

    # User features
    user_features = train_df.groupby('user_id').agg(
        total_interactions=('book_id', 'count'),
        avg_rating=('implicit_rating', 'mean'),
        unique_books=('book_id', 'nunique')
    ).reset_index()

    # Item features
    item_features = train_df.groupby('book_id').agg(
        popularity=('user_id', 'count'),
        avg_rating=('implicit_rating', 'mean')
    ).reset_index()

    return interaction_matrix, user_features, item_features, user_map, item_map
```

#### Step 3: Model Training
```python
# ml-pipeline/src/train.py
"""
Train recommendation model sử dụng Surprise library
(lightweight, chạy CPU, dễ hiểu cho người mới)
"""

import mlflow
import mlflow.sklearn
from surprise import SVD, Dataset, Reader, accuracy
from surprise.model_selection import cross_validate
import joblib

def train_model(train_data_path, experiment_name="bookstore-recommender"):
    mlflow.set_experiment(experiment_name)

    with mlflow.start_run() as run:
        # Load data
        reader = Reader(rating_scale=(1, 5))
        train_df = pd.read_csv(train_data_path)
        data = Dataset.load_from_df(
            train_df[['user_id', 'book_id', 'implicit_rating']], reader
        )

        # Hyperparameters
        params = {
            'n_factors': 50,       # Số latent factors
            'n_epochs': 20,        # Số epochs
            'lr_all': 0.005,       # Learning rate
            'reg_all': 0.02,       # Regularization
        }

        # Log params
        mlflow.log_params(params)

        # Train
        model = SVD(**params)
        trainset = data.build_full_trainset()
        model.fit(trainset)

        # Cross-validation
        cv_results = cross_validate(model, data, measures=['RMSE', 'MAE'], cv=3)

        # Log metrics
        mlflow.log_metric("rmse_mean", cv_results['test_rmse'].mean())
        mlflow.log_metric("rmse_std", cv_results['test_rmse'].std())
        mlflow.log_metric("mae_mean", cv_results['test_mae'].mean())
        mlflow.log_metric("train_size", len(train_df))

        # Save model
        mlflow.sklearn.log_model(model, "recommendation_model")

        # Register model nếu đủ tốt
        rmse = cv_results['test_rmse'].mean()
        if rmse < 1.0:  # Threshold
            mlflow.register_model(
                f"runs:/{run.info.run_id}/recommendation_model",
                "bookstore-recommender"
            )
            mlflow.log_metric("model_registered", 1)
        else:
            mlflow.log_metric("model_registered", 0)

        return run.info.run_id, rmse
```

#### Step 4: Model Evaluation
```python
# ml-pipeline/src/evaluate.py
"""
Evaluate model trên test set + so sánh với model đang production
"""

def evaluate_model(run_id, test_data_path):
    # Load new model
    new_model = mlflow.sklearn.load_model(f"runs:/{run_id}/recommendation_model")

    # Load current production model
    try:
        prod_model = mlflow.sklearn.load_model(
            "models:/bookstore-recommender/Production"
        )
        has_prod_model = True
    except:
        has_prod_model = False

    # Evaluate on test set
    test_df = pd.read_csv(test_data_path)
    reader = Reader(rating_scale=(1, 5))
    testset = Dataset.load_from_df(
        test_df[['user_id', 'book_id', 'implicit_rating']], reader
    ).build_full_trainset().build_testset()

    # New model metrics
    new_predictions = new_model.test(testset)
    new_rmse = accuracy.rmse(new_predictions)
    new_mae = accuracy.mae(new_predictions)

    results = {
        "new_model_rmse": new_rmse,
        "new_model_mae": new_mae,
        "should_deploy": True
    }

    # Compare với production
    if has_prod_model:
        prod_predictions = prod_model.test(testset)
        prod_rmse = accuracy.rmse(prod_predictions)

        improvement = (prod_rmse - new_rmse) / prod_rmse * 100
        results["prod_model_rmse"] = prod_rmse
        results["improvement_pct"] = improvement
        results["should_deploy"] = improvement > -5  # Cho phép giảm tối đa 5%

    return results
```

#### Step 5: Model Serving
```python
# services/ml-serving/app.py
"""
FastAPI service để serve recommendations
Expose Prometheus metrics cho monitoring
"""

from fastapi import FastAPI, HTTPException
from prometheus_client import Counter, Histogram, Gauge, generate_latest
import mlflow
import time
import numpy as np

app = FastAPI(title="ML Recommendation Service")

# ===== Prometheus Metrics =====
PREDICTION_COUNTER = Counter(
    'ml_prediction_requests_total',
    'Total prediction requests',
    ['status']  # success, error
)
PREDICTION_LATENCY = Histogram(
    'ml_prediction_latency_seconds',
    'Prediction latency',
    buckets=[0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0]
)
MODEL_VERSION = Gauge(
    'ml_model_version_info',
    'Current model version',
    ['version', 'stage']
)
DATA_DRIFT = Gauge(
    'ml_data_drift_score',
    'Data drift score (PSI)'
)
RECOMMENDATION_CTR = Gauge(
    'ml_recommendation_ctr',
    'Click-through rate of recommendations'
)

# ===== Model Loading =====
class ModelManager:
    def __init__(self):
        self.model = None
        self.version = None
        self.load_model()

    def load_model(self):
        """Load model từ MLflow Registry"""
        try:
            self.model = mlflow.sklearn.load_model(
                "models:/bookstore-recommender/Production"
            )
            # Get version info
            client = mlflow.tracking.MlflowClient()
            versions = client.get_latest_versions("bookstore-recommender", stages=["Production"])
            if versions:
                self.version = versions[0].version
                MODEL_VERSION.labels(version=self.version, stage="production").set(1)
        except Exception as e:
            print(f"Error loading model: {e}")

    def predict(self, user_id: int, candidate_book_ids: list, top_n: int = 10):
        """Predict top-N recommendations cho user"""
        predictions = []
        for book_id in candidate_book_ids:
            pred = self.model.predict(user_id, book_id)
            predictions.append((book_id, pred.est))

        # Sort by predicted rating, return top N
        predictions.sort(key=lambda x: x[1], reverse=True)
        return predictions[:top_n]

model_manager = ModelManager()

# ===== API Endpoints =====
@app.get("/recommend/{user_id}")
async def get_recommendations(user_id: int, top_n: int = 10):
    start_time = time.time()

    try:
        # Lấy candidate books (chưa mua/xem)
        candidate_ids = get_candidate_books(user_id)  # từ DB/cache

        # Predict
        recommendations = model_manager.predict(user_id, candidate_ids, top_n)

        # Log metrics
        latency = time.time() - start_time
        PREDICTION_COUNTER.labels(status='success').inc()
        PREDICTION_LATENCY.observe(latency)

        # Log vào DB cho monitoring
        log_recommendation(user_id, recommendations, model_manager.version, latency)

        return {
            "user_id": user_id,
            "recommendations": [
                {"book_id": bid, "predicted_score": round(score, 2)}
                for bid, score in recommendations
            ],
            "model_version": model_manager.version,
            "latency_ms": round(latency * 1000, 2)
        }
    except Exception as e:
        PREDICTION_COUNTER.labels(status='error').inc()
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/model/reload")
async def reload_model():
    """Endpoint để trigger reload model mới"""
    model_manager.load_model()
    return {"status": "reloaded", "version": model_manager.version}

@app.get("/metrics")
async def metrics():
    """Prometheus metrics endpoint"""
    return Response(generate_latest(), media_type="text/plain")

@app.get("/health")
async def health():
    return {"status": "healthy", "model_loaded": model_manager.model is not None}
```

#### Step 6: Model Monitoring (Drift Detection)
```python
# ml-pipeline/src/monitoring/drift_detector.py
"""
Chạy như CronJob trên K8s, check data drift định kỳ
Nếu drift vượt threshold → trigger retrain pipeline
"""

from scipy.stats import ks_2samp
import numpy as np
from prometheus_client import push_to_gateway, Gauge

# PSI (Population Stability Index) - phổ biến trong production
def calculate_psi(expected, actual, bins=10):
    """
    PSI < 0.1: Không có drift
    0.1 < PSI < 0.2: Drift nhẹ, theo dõi
    PSI > 0.2: Drift đáng kể, cần retrain
    """
    expected_percents, bin_edges = np.histogram(expected, bins=bins, density=True)
    actual_percents, _ = np.histogram(actual, bins=bin_edges, density=True)

    # Avoid division by zero
    expected_percents = np.clip(expected_percents, 0.001, None)
    actual_percents = np.clip(actual_percents, 0.001, None)

    psi = np.sum(
        (actual_percents - expected_percents) *
        np.log(actual_percents / expected_percents)
    )
    return psi

def check_drift():
    # Lấy training data distribution
    train_ratings = load_training_distribution()

    # Lấy recent prediction data (7 ngày gần nhất)
    recent_ratings = load_recent_predictions()

    # Calculate PSI
    psi_score = calculate_psi(train_ratings, recent_ratings)

    # Push metric to Prometheus
    drift_gauge = Gauge('ml_data_drift_score', 'PSI score')
    drift_gauge.set(psi_score)
    push_to_gateway('prometheus-pushgateway:9091', job='drift_detector', registry=registry)

    # Alert nếu drift cao
    if psi_score > 0.2:
        trigger_retrain_pipeline()  # Call Jenkins API
        send_alert(f"⚠️ Data drift detected! PSI={psi_score:.3f}")

    return psi_score
```

---

## 🔧 Công nghệ Stack Tổng hợp

### Application Stack
| Component | Công nghệ | Mục đích |
|-----------|-----------|----------|
| Frontend | React + Tailwind CSS | UI bookstore |
| API Gateway | Node.js (Express) | Routing, auth, rate limit |
| Backend Services | Node.js + Python (FastAPI) | Business logic |
| Database | PostgreSQL | Data chính |
| Cache | Redis | Cache features + sessions |
| Storage | GCS (Google Cloud Storage) | Book images, ML artifacts |

### MLOps Stack
| Component | Công nghệ | Mục đích |
|-----------|-----------|----------|
| ML Framework | scikit-surprise / scikit-learn | Train recommendation model |
| Experiment Tracking | MLflow | Track params, metrics, artifacts |
| Model Registry | MLflow Model Registry | Versioning, staging, production |
| Model Serving | FastAPI + Uvicorn | REST API serving |
| Data Versioning | GCS + timestamp folders | Dataset versioning |
| ML Pipeline | Jenkins Pipeline (hoặc Kubeflow Pipelines lite) | Orchestrate train → eval → deploy |
| Feature Cache | Redis | Low-latency feature serving |

### DevSecOps Stack
| Component | Công nghệ | Mục đích |
|-----------|-----------|----------|
| Infrastructure | Terraform | IaC cho GCP |
| Container Orchestration | GKE (Kubernetes) | Deploy & manage |
| CI/CD | Jenkins (trên GKE) | Pipeline automation |
| Helm | Helm Charts | Package K8s manifests |
| SAST | SonarQube | Static code analysis |
| Secret Scan | Gitleaks | Detect hardcoded secrets |
| Dependency Scan | Trivy | SCA vulnerabilities |
| Image Scan | Trivy | Container image scan |
| Dockerfile Lint | Hadolint | Best practices |
| K8s Policies | OPA Gatekeeper | Admission control |
| Runtime Security | Falco | Runtime threat detection |
| Network | Network Policies | Microsegmentation |
| WAF | Cloud Armor | Web application firewall |

### Monitoring Stack
| Component | Công nghệ | Mục đích |
|-----------|-----------|----------|
| Metrics | Prometheus | Collect & store metrics |
| Dashboards | Grafana | Visualize everything |
| Alerting | Alertmanager + Grafana | Alert khi có issue |
| Log | GCP Cloud Logging / Loki | Centralized logs |
| ML Monitoring | Custom exporter + Prometheus | Model performance tracking |

---

## 📋 Lộ trình triển khai (14 tuần)

### Phase 1: Foundation & App (Tuần 1-3)

#### Tuần 1: GCP Infrastructure
- [ ] Setup GCP project, billing, budget alerts ($100/month)
- [ ] Viết Terraform cho:
  ```
  terraform/
  ├── modules/
  │   ├── gke/          # GKE cluster (spot instances)
  │   ├── network/      # VPC, subnets, firewall rules
  │   ├── iam/          # Service accounts, roles
  │   ├── storage/      # GCS buckets (ML artifacts, data)
  │   └── registry/     # Artifact Registry
  ├── environments/
  │   ├── dev/
  │   └── prod/
  └── backend.tf        # Remote state (GCS)
  ```
- [ ] Deploy GKE cluster (e2-standard-2, spot VMs)
- [ ] Setup namespaces: `dev`, `staging`, `prod`, `ml`, `monitoring`, `jenkins`

#### Tuần 2: App Development
- [ ] Viết Frontend (React) — simple bookstore UI
  - Trang chủ: danh sách sách + "Gợi ý cho bạn"
  - Trang chi tiết sách
  - Trang đăng nhập/đăng ký
  - Trang lịch sử đơn hàng
- [ ] Viết Backend services (CRUD cơ bản)
- [ ] Setup PostgreSQL + Redis trên K8s
- [ ] Import seed data (BookCrossing dataset)
- [ ] Viết docker-compose.yml cho local dev

#### Tuần 3: Containerize & First Deploy
- [ ] Viết Dockerfile (multi-stage) cho mỗi service
- [ ] Viết Helm charts
- [ ] Deploy lên GKE namespace `dev`
- [ ] Verify app hoạt động end-to-end

```
project-root/
├── services/
│   ├── frontend/         # React app
│   ├── api-gateway/      # Express.js gateway
│   ├── user-service/     # Node.js
│   ├── book-service/     # FastAPI
│   ├── order-service/    # Node.js
│   └── ml-serving/       # FastAPI (model serving)
├── ml-pipeline/
│   ├── src/
│   │   ├── data_pipeline.py
│   │   ├── feature_engineering.py
│   │   ├── train.py
│   │   ├── evaluate.py
│   │   └── monitoring/
│   │       └── drift_detector.py
│   ├── Dockerfile
│   ├── requirements.txt
│   └── tests/
├── terraform/
├── jenkins/
│   ├── pipelines/
│   │   ├── app-pipeline.groovy
│   │   ├── ml-pipeline.groovy
│   │   └── infra-pipeline.groovy
│   └── shared-library/
├── helm/
│   ├── bookstore/        # Umbrella chart
│   └── ml-platform/      # MLflow, training jobs
├── monitoring/
│   ├── prometheus/
│   │   ├── prometheus-values.yaml
│   │   └── rules/
│   │       ├── app-alerts.yaml
│   │       └── ml-alerts.yaml
│   └── grafana/
│       └── dashboards/
│           ├── app-overview.json
│           ├── ml-performance.json
│           └── security.json
├── security/
│   ├── network-policies/
│   ├── gatekeeper/
│   ├── falco/
│   └── sonarqube/
├── docker-compose.yml
├── Makefile
└── README.md
```

---

### Phase 2: CI/CD Pipelines (Tuần 4-6)

#### Tuần 4: Jenkins Setup + App CI/CD
- [ ] Deploy Jenkins trên GKE bằng Helm
- [ ] Viết App CI/CD Pipeline (Jenkinsfile):

```groovy
// jenkins/pipelines/app-pipeline.groovy
pipeline {
    agent {
        kubernetes {
            yaml '''
                apiVersion: v1
                kind: Pod
                spec:
                  containers:
                  - name: docker
                    image: docker:24-dind
                    securityContext:
                      privileged: true
                  - name: helm
                    image: alpine/helm:latest
                    command: ["sleep", "infinity"]
                  - name: trivy
                    image: aquasec/trivy:latest
                    command: ["sleep", "infinity"]
            '''
        }
    }

    environment {
        REGISTRY = "asia-southeast1-docker.pkg.dev/PROJECT/bookstore"
        SERVICE = "${params.SERVICE_NAME}"
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Secret Scan') {
            steps {
                sh 'gitleaks detect --source . --report-path gitleaks-report.json'
            }
        }

        stage('Unit Test') {
            steps {
                container('docker') {
                    sh "cd services/${SERVICE} && docker compose run --rm test"
                }
            }
        }

        stage('SAST - SonarQube') {
            steps {
                withSonarQubeEnv('sonarqube') {
                    sh "sonar-scanner -Dsonar.projectKey=${SERVICE}"
                }
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Build Image') {
            steps {
                container('docker') {
                    sh """
                        docker build -t ${REGISTRY}/${SERVICE}:${BUILD_NUMBER} \
                          -f services/${SERVICE}/Dockerfile services/${SERVICE}/
                    """
                }
            }
        }

        stage('Image Scan - Trivy') {
            steps {
                container('trivy') {
                    sh """
                        trivy image --severity HIGH,CRITICAL \
                          --exit-code 1 \
                          ${REGISTRY}/${SERVICE}:${BUILD_NUMBER}
                    """
                }
            }
        }

        stage('Push Image') {
            steps {
                container('docker') {
                    sh "docker push ${REGISTRY}/${SERVICE}:${BUILD_NUMBER}"
                }
            }
        }

        stage('Deploy to Dev') {
            steps {
                container('helm') {
                    sh """
                        helm upgrade --install ${SERVICE} ./helm/bookstore/charts/${SERVICE} \
                          --namespace dev \
                          --set image.tag=${BUILD_NUMBER}
                    """
                }
            }
        }

        stage('Integration Tests') {
            steps {
                sh "cd services/${SERVICE} && npm run test:integration"
            }
        }

        stage('Deploy to Staging') {
            steps {
                container('helm') {
                    sh """
                        helm upgrade --install ${SERVICE} ./helm/bookstore/charts/${SERVICE} \
                          --namespace staging \
                          --set image.tag=${BUILD_NUMBER}
                    """
                }
            }
        }

        stage('Deploy to Prod') {
            when { branch 'main' }
            input { message "Deploy to Production?" }
            steps {
                container('helm') {
                    sh """
                        helm upgrade --install ${SERVICE} ./helm/bookstore/charts/${SERVICE} \
                          --namespace prod \
                          --set image.tag=${BUILD_NUMBER} \
                          --set replicaCount=2
                    """
                }
            }
        }
    }

    post {
        failure {
            // Slack/Discord notification
            sh 'curl -X POST ${WEBHOOK_URL} -d "Pipeline failed: ${SERVICE} #${BUILD_NUMBER}"'
        }
    }
}
```

#### Tuần 5: ML CI/CD Pipeline ⭐

```groovy
// jenkins/pipelines/ml-pipeline.groovy
pipeline {
    agent {
        kubernetes {
            yaml '''
                apiVersion: v1
                kind: Pod
                spec:
                  containers:
                  - name: ml
                    image: python:3.11-slim
                    command: ["sleep", "infinity"]
                    resources:
                      requests:
                        cpu: "1"
                        memory: "2Gi"
                      limits:
                        cpu: "2"
                        memory: "4Gi"
                  - name: trivy
                    image: aquasec/trivy:latest
                    command: ["sleep", "infinity"]
            '''
        }
    }

    parameters {
        choice(name: 'TRIGGER', choices: ['manual', 'scheduled', 'drift_detected'],
               description: 'What triggered this pipeline')
    }

    environment {
        MLFLOW_TRACKING_URI = "http://mlflow.ml.svc:5000"
        DATA_BUCKET = "gs://bookstore-ml-data"
        REGISTRY = "asia-southeast1-docker.pkg.dev/PROJECT/bookstore"
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Install Dependencies') {
            steps {
                container('ml') {
                    sh '''
                        pip install -r ml-pipeline/requirements.txt
                        pip install mlflow scikit-surprise pandas sqlalchemy
                    '''
                }
            }
        }

        // ===== DATA STAGE =====
        stage('Data Collection') {
            steps {
                container('ml') {
                    sh 'python ml-pipeline/src/data_pipeline.py'
                }
            }
        }

        stage('Data Validation') {
            steps {
                container('ml') {
                    sh '''
                        python ml-pipeline/src/validate_data.py \
                          --min-rows 1000 \
                          --min-users 100 \
                          --min-items 50
                    '''
                }
            }
        }

        // ===== SECURITY SCAN =====
        stage('Dependency Scan') {
            steps {
                container('trivy') {
                    sh 'trivy fs --severity HIGH,CRITICAL ml-pipeline/'
                }
            }
        }

        // ===== TRAINING STAGE =====
        stage('Feature Engineering') {
            steps {
                container('ml') {
                    sh 'python ml-pipeline/src/feature_engineering.py'
                }
            }
        }

        stage('Model Training') {
            steps {
                container('ml') {
                    sh 'python ml-pipeline/src/train.py'
                    // Output: MLflow run_id
                }
            }
        }

        // ===== EVALUATION STAGE =====
        stage('Model Evaluation') {
            steps {
                container('ml') {
                    script {
                        def result = sh(
                            script: 'python ml-pipeline/src/evaluate.py --output json',
                            returnStdout: true
                        ).trim()
                        def eval = readJSON text: result

                        echo "New RMSE: ${eval.new_model_rmse}"
                        echo "Improvement: ${eval.improvement_pct}%"

                        if (!eval.should_deploy) {
                            error("Model không đạt tiêu chuẩn deploy. RMSE regression > 5%")
                        }
                    }
                }
            }
        }

        stage('Model Bias & Fairness Check') {
            steps {
                container('ml') {
                    sh '''
                        python ml-pipeline/src/fairness_check.py \
                          --check-popularity-bias \
                          --check-coverage
                    '''
                }
            }
        }

        // ===== DEPLOYMENT STAGE =====
        stage('Promote to Production') {
            input { message "Promote model to Production?" }
            steps {
                container('ml') {
                    sh '''
                        python -c "
                        import mlflow
                        client = mlflow.tracking.MlflowClient()
                        # Get latest version
                        versions = client.get_latest_versions('bookstore-recommender', stages=['None'])
                        if versions:
                            client.transition_model_version_stage(
                                name='bookstore-recommender',
                                version=versions[0].version,
                                stage='Production',
                                archive_existing_versions=True
                            )
                        "
                    '''
                }
            }
        }

        stage('Reload Model in Serving') {
            steps {
                sh 'curl -X POST http://ml-serving.prod.svc:8001/model/reload'
            }
        }

        stage('Smoke Test') {
            steps {
                sh '''
                    # Verify model serving hoạt động
                    response=$(curl -s http://ml-serving.prod.svc:8001/recommend/1?top_n=5)
                    echo "Smoke test response: $response"

                    # Check response có recommendations
                    echo $response | python -c "
                    import json, sys
                    data = json.load(sys.stdin)
                    assert len(data['recommendations']) == 5, 'Expected 5 recs'
                    assert data['model_version'] is not None, 'No model version'
                    print('✅ Smoke test passed!')
                    "
                '''
            }
        }
    }

    post {
        always {
            // Archive ML reports
            archiveArtifacts artifacts: 'ml-pipeline/reports/**', allowEmptyArchive: true
        }
        success {
            sh 'curl -X POST ${WEBHOOK_URL} -d "✅ ML Pipeline success! Model deployed."'
        }
        failure {
            sh 'curl -X POST ${WEBHOOK_URL} -d "❌ ML Pipeline failed at stage: ${env.STAGE_NAME}"'
        }
    }
}
```

#### Tuần 6: Pipeline Automation & Triggers
- [ ] Setup webhook: Git push → App pipeline trigger
- [ ] Setup CronJob: Weekly retrain schedule
- [ ] Drift detector → Jenkins API trigger (auto retrain)
- [ ] Parallel stages optimization
- [ ] Jenkins Shared Library cho common functions
- [ ] Notification integration (Slack/Discord)

```yaml
# K8s CronJob cho scheduled retrain
apiVersion: batch/v1
kind: CronJob
metadata:
  name: ml-scheduled-retrain
  namespace: ml
spec:
  schedule: "0 2 * * 0"  # Mỗi Chủ nhật 2AM
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: trigger
            image: curlimages/curl:latest
            command:
            - /bin/sh
            - -c
            - |
              curl -X POST "http://jenkins.jenkins.svc:8080/job/ml-pipeline/buildWithParameters" \
                --user "${JENKINS_USER}:${JENKINS_TOKEN}" \
                --data "TRIGGER=scheduled"
          restartPolicy: Never

---
# CronJob cho drift detection (chạy hàng ngày)
apiVersion: batch/v1
kind: CronJob
metadata:
  name: ml-drift-detector
  namespace: ml
spec:
  schedule: "0 6 * * *"  # 6AM mỗi ngày
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: drift-check
            image: REGISTRY/drift-detector:latest
            env:
            - name: MLFLOW_TRACKING_URI
              value: "http://mlflow.ml.svc:5000"
            - name: PROMETHEUS_PUSHGATEWAY
              value: "prometheus-pushgateway.monitoring.svc:9091"
            - name: DRIFT_THRESHOLD
              value: "0.2"
          restartPolicy: Never
```

---

### Phase 3: Monitoring & Observability (Tuần 7-9)

#### Tuần 7: Prometheus + Grafana Setup
- [ ] Deploy Prometheus + Grafana bằng Helm:
  ```bash
  helm install monitoring prometheus-community/kube-prometheus-stack \
    -n monitoring -f monitoring/prometheus/values.yaml
  ```
- [ ] Cấu hình ServiceMonitor cho mỗi microservice
- [ ] Setup Prometheus scrape config cho ML metrics

```yaml
# monitoring/prometheus/values.yaml (key configs)
prometheus:
  prometheusSpec:
    serviceMonitorSelector: {}  # Scrape all ServiceMonitors
    additionalScrapeConfigs:
    - job_name: 'ml-serving'
      kubernetes_sd_configs:
      - role: pod
        namespaces:
          names: ['prod', 'staging']
      relabel_configs:
      - source_labels: [__meta_kubernetes_pod_label_app]
        regex: ml-serving
        action: keep

alertmanager:
  config:
    global:
      resolve_timeout: 5m
    route:
      group_by: ['alertname', 'severity']
      receiver: 'slack-notifications'
    receivers:
    - name: 'slack-notifications'
      slack_configs:
      - api_url: '${SLACK_WEBHOOK}'
        channel: '#alerts'
        title: '{{ .GroupLabels.alertname }}'
        text: '{{ .Annotations.description }}'

---
# ServiceMonitor cho ML Serving
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: ml-serving-monitor
  namespace: monitoring
spec:
  selector:
    matchLabels:
      app: ml-serving
  namespaceSelector:
    matchNames: [prod, staging]
  endpoints:
  - port: http
    path: /metrics
    interval: 15s
```

#### Tuần 8: Grafana Dashboards
- [ ] Dashboard 1: Application Overview
- [ ] Dashboard 2: ML Model Performance ⭐
- [ ] Dashboard 3: Infrastructure
- [ ] Dashboard 4: Security

```yaml
# monitoring/prometheus/rules/ml-alerts.yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: ml-alerts
  namespace: monitoring
spec:
  groups:
  - name: ml.rules
    rules:
    # Model latency cao
    - alert: MLHighLatency
      expr: histogram_quantile(0.95, rate(ml_prediction_latency_seconds_bucket[5m])) > 0.5
      for: 5m
      labels:
        severity: warning
      annotations:
        description: "ML prediction p95 latency > 500ms (current: {{ $value }}s)"

    # Data drift detected
    - alert: MLDataDrift
      expr: ml_data_drift_score > 0.2
      for: 1h
      labels:
        severity: critical
      annotations:
        description: "Data drift PSI score: {{ $value }} (threshold: 0.2). Consider retraining."

    # Model error rate cao
    - alert: MLHighErrorRate
      expr: rate(ml_prediction_requests_total{status="error"}[5m]) / rate(ml_prediction_requests_total[5m]) > 0.05
      for: 5m
      labels:
        severity: critical
      annotations:
        description: "ML prediction error rate > 5%: {{ $value }}"

    # CTR drop
    - alert: MLCTRDrop
      expr: ml_recommendation_ctr < 0.02
      for: 24h
      labels:
        severity: warning
      annotations:
        description: "Recommendation CTR dropped below 2% (current: {{ $value }})"

    # Model chưa được reload quá lâu
    - alert: MLStaleModel
      expr: (time() - ml_model_reload_timestamp) > 604800  # 7 days
      for: 1h
      labels:
        severity: info
      annotations:
        description: "ML model has not been updated for more than 7 days"
```

#### Tuần 9: Advanced Monitoring
- [ ] Implement CTR tracking (user click recommendations → log)
- [ ] Drift detection dashboard
- [ ] A/B testing framework cơ bản
- [ ] Log aggregation (GCP Cloud Logging hoặc Loki)
- [ ] Setup PagerDuty/Discord alerting rules

---

### Phase 4: DevSecOps Integration (Tuần 10-12)

#### Tuần 10: Shift-Left Security
- [ ] **Pre-commit hooks:**
  ```yaml
  # .pre-commit-config.yaml
  repos:
    - repo: https://github.com/gitleaks/gitleaks
      rev: v8.18.0
      hooks:
        - id: gitleaks
    - repo: https://github.com/hadolint/hadolint
      rev: v2.12.0
      hooks:
        - id: hadolint
  ```
- [ ] **SonarQube** deploy trên K8s, integrate vào Jenkins
- [ ] **Trivy** scan dependencies + images trong pipeline
- [ ] **ML-specific security:**
  - Scan ML dependencies (numpy, scipy, torch thường có CVEs)
  - Validate model file integrity (hash check)
  - Sanitize input data (prevent ML injection)

```python
# ml-pipeline/src/security/model_security.py
"""
ML-specific security checks
"""
import hashlib
import json

def verify_model_integrity(model_path, expected_hash):
    """Verify model file chưa bị tamper"""
    with open(model_path, 'rb') as f:
        actual_hash = hashlib.sha256(f.read()).hexdigest()
    if actual_hash != expected_hash:
        raise SecurityError(f"Model integrity check failed! Expected {expected_hash}, got {actual_hash}")
    return True

def sanitize_prediction_input(user_id, book_ids):
    """Prevent injection attacks qua prediction input"""
    if not isinstance(user_id, int) or user_id < 0:
        raise ValueError("Invalid user_id")
    if not all(isinstance(bid, int) and bid > 0 for bid in book_ids):
        raise ValueError("Invalid book_ids")
    if len(book_ids) > 1000:
        raise ValueError("Too many book_ids (max 1000)")
    return True

def check_model_fairness(predictions, sensitive_groups):
    """Basic fairness check - ensure model doesn't discriminate"""
    group_scores = {}
    for group, preds in zip(sensitive_groups, predictions):
        if group not in group_scores:
            group_scores[group] = []
        group_scores[group].append(preds)

    # Check disparate impact
    scores_by_group = {g: np.mean(s) for g, s in group_scores.items()}
    max_score = max(scores_by_group.values())
    min_score = min(scores_by_group.values())

    if max_score > 0 and min_score / max_score < 0.8:
        return False, "Potential fairness issue detected"
    return True, "OK"
```

#### Tuần 11: Kubernetes Security
- [ ] **Network Policies:**
  ```yaml
  # Chỉ ml-serving mới được gọi đến MLflow
  apiVersion: networking.k8s.io/v1
  kind: NetworkPolicy
  metadata:
    name: mlflow-access
    namespace: ml
  spec:
    podSelector:
      matchLabels:
        app: mlflow
    policyTypes: ["Ingress"]
    ingress:
    - from:
      - podSelector:
          matchLabels:
            app: ml-serving
      - podSelector:
          matchLabels:
            app: ml-training
      ports:
      - port: 5000
  ```
- [ ] **OPA Gatekeeper** policies (require resource limits, no root, trusted registry)
- [ ] **Pod Security Contexts** cho mọi deployment
- [ ] **Secrets Management** (GCP Secret Manager + External Secrets Operator)
- [ ] **RBAC** configuration

#### Tuần 12: Runtime Security
- [ ] Deploy **Falco** cho runtime threat detection
- [ ] **DAST** scan với OWASP ZAP (scan API endpoints)
- [ ] Security dashboard trên Grafana
- [ ] Incident response runbook

---

### Phase 5: Polish & Advanced (Tuần 13-14)

#### Tuần 13:
- [ ] A/B testing cho models (canary deployment)
- [ ] Cost optimization review
- [ ] Load testing (k6 hoặc locust)
- [ ] Chaos engineering cơ bản

#### Tuần 14:
- [ ] Documentation hoàn chỉnh
- [ ] Architecture Decision Records (ADRs)
- [ ] Demo video
- [ ] Tổng kết & retrospective
- [ ] Viết blog post / README showcase

---

## 🔐 DevSecOps + MLOps Pipeline Hoàn Chỉnh

```
┌──────────────────────────────────────────────────────────────────────────┐
│                     APP CI/CD PIPELINE (Jenkins)                         │
│                                                                          │
│  Checkout → Secret Scan → Unit Test → SAST → Build → Image Scan         │
│     → Push → Deploy Dev → Integration Test → Deploy Staging              │
│     → [Manual Gate] → Deploy Prod                                        │
│                                                                          │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────┐
│                     ML CI/CD PIPELINE (Jenkins)                          │
│                                                                          │
│  Triggers: Manual | Scheduled (weekly) | Drift Detected                  │
│                                                                          │
│  Checkout → Dep Scan → Data Collect → Data Validate → Feature Eng       │
│     → Train (+ MLflow log) → Evaluate (vs Production)                    │
│     → Fairness Check → [Manual Gate] → Promote to Prod                   │
│     → Reload Model → Smoke Test                                          │
│                                                                          │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────┐
│                     CONTINUOUS MONITORING                                 │
│                                                                          │
│  Prometheus ──► Grafana Dashboards                                       │
│      │              ├── App: latency, errors, throughput                  │
│      │              ├── ML: prediction latency, CTR, drift score         │
│      │              ├── Infra: CPU, memory, pods                         │
│      │              └── Security: failed auth, Falco alerts              │
│      │                                                                    │
│      ├──► Alertmanager ──► Slack/Discord                                 │
│      │         ├── MLHighLatency (p95 > 500ms)                           │
│      │         ├── MLDataDrift (PSI > 0.2) ──► Trigger ML Pipeline       │
│      │         ├── MLHighErrorRate (> 5%)                                 │
│      │         └── MLCTRDrop (< 2%)                                      │
│      │                                                                    │
│      └──► Drift Detector (CronJob daily) ──► Jenkins ML Pipeline         │
│                                                                          │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────┐
│                     SECURITY LAYERS                                      │
│                                                                          │
│  Pre-commit: Gitleaks + Hadolint                                         │
│  CI: SonarQube (SAST) + Trivy (SCA + Image Scan)                        │
│  K8s: OPA Gatekeeper + Network Policies + RBAC + Pod Security            │
│  Runtime: Falco + Cloud Armor (WAF)                                      │
│  ML-specific: Model integrity check + Input sanitization + Fairness      │
│                                                                          │
└──────────────────────────────────────────────────────────────────────────┘
```

---

## 💰 Ước tính chi phí GCP (~$60-90/tháng)

| Resource | Cấu hình | Chi phí/tháng |
|----------|----------|---------------|
| GKE Autopilot | Pay per pod usage | $30-50 |
| Artifact Registry | < 1 GB | ~$1 |
| GCS Storage | ML artifacts + data ~5GB | ~$1 |
| Load Balancer | 1 forwarding rule | ~$18 |
| Misc (networking, logs) | | ~$5-10 |
| **Tổng ước tính** | | **~$55-80** |

### 💡 Tips tiết kiệm:
1. **GKE Autopilot** — chỉ trả tiền pods đang chạy (thay vì trả cả node idle)
2. **Spot Pods** — cho training jobs và non-critical workloads
3. **Scale to 0** khi không dùng: `kubectl scale deployment --replicas=0`
4. **Database trong K8s** thay vì Cloud SQL ($10+ saved)
5. **Budget alerts** tại $50, $80, $100
6. **Dùng lightweight tools:** MLflow thay vì Vertex AI, Surprise thay vì TensorFlow

---

## ✅ Definition of Done

### Phase 1: Foundation ✅
- [ ] `terraform apply` thành công
- [ ] App chạy end-to-end trên GKE (tạo account → xem sách → đặt hàng)
- [ ] Database có seed data

### Phase 2: CI/CD ✅
- [ ] Git push → App pipeline tự động chạy
- [ ] ML pipeline train → evaluate → deploy model thành công
- [ ] `/recommend/{user_id}` trả về kết quả từ trained model
- [ ] Rollback hoạt động cho cả app và model

### Phase 3: Monitoring ✅
- [ ] Grafana dashboard hiển thị ML metrics (latency, drift, CTR)
- [ ] Alert fire khi simulate drift (inject bad data)
- [ ] Drift detection → auto trigger retrain pipeline

### Phase 4: Security ✅
- [ ] Pipeline fail khi phát hiện Critical vulnerability
- [ ] Network policies block unauthorized traffic
- [ ] Falco detect shell access trong container
- [ ] Model integrity verification pass

### Phase 5: Complete ✅
- [ ] Có thể demo: code change → build → scan → deploy → monitor → drift → retrain
- [ ] Documentation & architecture diagram hoàn chỉnh
- [ ] Chi phí < $100/tháng

---

## 📚 Tài liệu học tập

### MLOps
- [MLflow Documentation](https://mlflow.org/docs/latest/index.html)
- [Made With ML - MLOps Course](https://madewithml.com/)
- [Google MLOps Whitepaper](https://cloud.google.com/architecture/mlops-continuous-delivery-and-automation-pipelines-in-machine-learning)
- [Surprise Library Docs](https://surpriselib.com/)

### DevSecOps
- [OWASP DevSecOps Guideline](https://owasp.org/www-project-devsecops-guideline/)
- [Kubernetes Security Best Practices](https://kubernetes.io/docs/concepts/security/)

### Monitoring
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Dashboards](https://grafana.com/grafana/dashboards/)
- [ML Monitoring with Prometheus](https://prometheus.io/docs/practices/naming/)

### GCP & K8s
- [GKE Documentation](https://cloud.google.com/kubernetes-engine/docs)
- [Terraform GCP Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)

---

> 💪 **Lời khuyên cuối:**
> - **Tuần đầu** là quan trọng nhất — setup đúng foundation sẽ tiết kiệm rất nhiều thời gian sau này
> - **Đừng skip testing** — viết test cho ML code cũng quan trọng như app code
> - **Git commit thường xuyên** — mỗi feature nhỏ = 1 commit, dễ rollback
> - **Document while doing** — đừng để cuối mới viết doc, sẽ quên hết
> - **Focus vào flow, không phải perfection** — pipeline chạy end-to-end quan trọng hơn model accuracy cao

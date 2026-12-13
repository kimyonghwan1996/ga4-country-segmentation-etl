# GA4 BigQuery Country Segmentation ETL

GA4 이커머스 공개 샘플 데이터를 BigQuery에서 `raw → staging → mart` 구조로 적재하고, 국가별 시장 세그먼트를 산출하는 Python 프로젝트입니다.

기본 소스 데이터는 Google 공식 공개 데이터셋입니다.

```text
bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
```

## 1. 프로젝트 목표

- **Raw**: GA4 원본 이벤트 구조를 최대한 보존해 적재
- **Staging**: 분석하기 쉽게 이벤트, 아이템, 세션 단위로 평탄화
- **Mart**: 국가별 퍼널/매출/참여 지표와 시장 세그먼트 생성
- **User Mart**: 국가별 시장 컨텍스트를 가중치로 반영한 유저 세그먼트 생성
- **Optional ML**: BigQuery ML K-means로 국가 자동 군집화

## 2. 데이터 모델

```mermaid
flowchart LR
    A[BigQuery Public GA4 events_*] --> B[raw.events]
    B --> C[staging.stg_events]
    B --> D[staging.stg_items]
    C --> E[staging.stg_sessions]
    C --> F[mart.country_daily]
    C --> G[mart.country_features]
    G --> H[mart.country_segments]
    H --> I[mart.country_segment_summary]
    H --> L[mart.user_country_features]
    L --> M[mart.user_segments]
    M --> N[mart.user_segment_summary]
    G -. optional .-> J[BigQuery ML country_segment_kmeans_model]
    J -. optional .-> K[mart.country_segments_kmeans]
```

## 3. 생성되는 테이블

| Layer | Table | 설명 |
|---|---|---|
| raw | `raw.events` | GA4 원본 이벤트 + 적재 메타데이터 |
| staging | `staging.stg_events` | 이벤트 단위 평탄화 테이블 |
| staging | `staging.stg_items` | 아이템 단위 평탄화 테이블 |
| staging | `staging.stg_sessions` | 세션 단위 요약 테이블 |
| mart | `mart.country_daily` | 국가별 일자별 지표 |
| mart | `mart.country_features` | 국가별 세그먼트용 feature table |
| mart | `mart.country_segments` | 규칙 기반 국가 세그먼트 결과 |
| mart | `mart.country_segment_summary` | 국가 세그먼트별 요약 |
| mart | `mart.user_country_features` | 유저별 행동 feature + 국가 내 상대점수 + 국가 가중치 |
| mart | `mart.user_segments` | 국가 가중치 기반 유저 세그먼트 결과 |
| mart | `mart.user_segment_summary` | 국가/시장/유저 세그먼트별 요약 |
| ml | `mart.country_segment_kmeans_model` | 선택 실행: BigQuery ML K-means 모델 |
| ml | `mart.country_segments_kmeans` | 선택 실행: K-means 예측 결과 |

## 4. 세그먼트 분류 예시

| 세그먼트 | 해석 |
|---|---|
| 핵심 수익 시장 | 트래픽, 전환율, 객단가가 모두 강한 국가 |
| 관심 높지만 구매 낮은 시장 | 상품 조회/장바구니 반응은 높지만 구매 전환이 낮은 국가 |
| 결제 누수 시장 | 체크아웃 이후 구매 전환이 낮은 국가 |
| 탐색형 시장 | 이벤트 참여는 높지만 구매 전환이 낮은 국가 |
| 소규모 고효율 시장 | 규모는 작지만 구매 효율과 객단가가 좋은 국가 |
| 관찰 필요 시장 | 아직 명확한 성과 패턴이 약한 국가 |


## 5. 유저 세그먼트 설계

국가별 잠재고객 기준이 다르기 때문에 유저는 전 세계 공통 기준이 아니라 **주요 접속 국가 안에서 상대평가**합니다. 이후 국가 세그먼트에 따라 가중치를 다르게 부여합니다.

예를 들어, “관심 높지만 구매 낮은 시장”에서는 장바구니와 탐색 행동에 더 높은 가중치를 주고, “핵심 수익 시장”에서는 매출/구매 이력에 더 높은 가중치를 줍니다.

| 유저 세그먼트 | 해석 | 주요 액션 |
|---|---|---|
| VIP 구매 고객 | 국가 내 매출 상위권 구매자 | 멤버십, 번들, 신상품 선공개 |
| 구매 경험 고객 | 구매 장벽을 이미 넘은 고객 | 재구매 쿠폰, 관련 상품 추천 |
| 결제 직전 이탈 고객 | 체크아웃 진입 후 미구매 | 배송비/결제수단/반품 안내 리마케팅 |
| 고잠재 장바구니 고객 | 장바구니 행동은 있으나 미구매 | 장바구니 리마인드, 한정 할인 |
| 탐색 고관여 고객 | 상품 탐색량이 국가 내 상위권 | 비교 콘텐츠, 추천 상품 노출 |
| 신규 저관여 고객 | 최근 유입되었지만 행동 적음 | 브랜드/카테고리 인지도 콘텐츠 |
| 저우선순위 고객 | 전환 근거가 약함 | 추가 데이터 수집 후 재평가 |

유저 최종 점수는 아래 요소를 조합합니다.

```text
weighted_user_potential_score
= 국가 시장 기회 가중치
  × 국가 내 상대점수(intent, engagement, recency, value, hesitation)
  × 국가 세그먼트별 행동 가중치
```

## 6. 설치

```bash
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
pip install -e .
```

Google Cloud 인증:

```bash
gcloud auth application-default login
gcloud config set project YOUR_GCP_PROJECT_ID
```

## 7. 설정

```bash
cp config.example.yaml config.yaml
```

`config.yaml`에서 아래 값을 수정합니다.

```yaml
project_id: "YOUR_GCP_PROJECT_ID"
location: "US"

source:
  project: "bigquery-public-data"
  dataset: "ga4_obfuscated_sample_ecommerce"
  table_prefix: "events_"
  start_date: "2020-11-01"
  end_date: "2021-01-31"

target:
  raw_dataset: "ga4_raw"
  staging_dataset: "ga4_staging"
  mart_dataset: "ga4_mart"

segmentation:
  min_country_users: 30
```

## 8. 실행

예상 비용 확인용 dry-run:

```bash
ga4-etl --config config.yaml --steps raw,staging,mart --dry-run
```

실제 적재:

```bash
ga4-etl --config config.yaml --steps raw,staging,mart
```

BigQuery ML K-means까지 실행:

```bash
ga4-etl --config config.yaml --steps ml
```

특정 레이어만 다시 실행:

```bash
ga4-etl --config config.yaml --steps mart
```

생성 SQL 확인:

```bash
ga4-etl --config config.yaml --steps mart --print-sql
```

## 8-1. dbt로 실행 (권장)

같은 모델을 `dbt/` 아래 dbt 프로젝트로도 제공합니다. SQL 본문은 Python CLI 버전과 동일하고, 실행 순서는 `ref()` 의존 관계로 자동 결정됩니다.

```bash
pip install dbt-bigquery
cd dbt
cp profiles.example.yml profiles.yml   # project 값을 본인 GCP 프로젝트로 수정
dbt build --profiles-dir .             # raw → staging → mart 생성 + 테스트
dbt run-operation country_kmeans --profiles-dir .   # 선택: BigQuery ML K-means
```

| 항목 | Python CLI (`ga4-etl`) | dbt (`dbt/`) |
|---|---|---|
| 실행 순서 | `sql_runner.py`에 파일 순서를 직접 기록 | `ref()`로 자동 결정 |
| 일부만 실행 | `--steps mart` | `dbt build --select mart` 또는 `--select country_features+` |
| 기간·기준값 | `config.yaml` | `--vars '{start_date: "2020-11-01", end_date: "2020-11-30"}'` |
| 데이터 테스트 | 없음 | `not_null`, `unique`, `accepted_values` 19개 |
| 문서·계보 | README의 다이어그램 | `dbt docs generate` |
| 비용 확인 | `--dry-run` (스캔 바이트 출력) | profile의 `maximum_bytes_billed`로 상한 |

## 9. 결과 확인 SQL

```sql
SELECT *
FROM `YOUR_GCP_PROJECT_ID.ga4_mart.country_segments`
ORDER BY revenue DESC;
```

```sql
SELECT *
FROM `YOUR_GCP_PROJECT_ID.ga4_mart.country_segment_summary`
ORDER BY total_revenue DESC;
```

```sql
SELECT *
FROM `YOUR_GCP_PROJECT_ID.ga4_mart.user_segments`
ORDER BY weighted_user_potential_score DESC;
```

```sql
SELECT *
FROM `YOUR_GCP_PROJECT_ID.ga4_mart.user_segment_summary`
ORDER BY revenue DESC, users DESC;
```

## 10. 추천 발표 제목

**GA4 BigQuery 기반 국가별 시장 컨텍스트와 유저 잠재가치 세그먼트 분석**

## 11. 분석 한계

- `geo.country`는 사용자의 국적이 아니라 이벤트 발생 시점의 접속 국가로 해석해야 합니다.
- 공개 샘플 데이터는 난독화되어 있어 `<Other>`, `NULL`, 빈 문자열이 포함될 수 있습니다.
- 실제 자사 GA4 데이터로 확장할 때는 소스 dataset만 변경하면 같은 구조를 재사용할 수 있습니다.
- `user_pseudo_id`는 브라우저/디바이스 기반 식별자에 가까우므로, 실제 회원 단위 CRM ID와는 다를 수 있습니다.

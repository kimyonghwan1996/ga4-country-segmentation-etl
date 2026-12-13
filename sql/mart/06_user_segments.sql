-- Mart layer: final user segmentation with country-adjusted weights.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.user_segments`
CLUSTER BY country_segment, user_segment, country
AS
SELECT
  user_pseudo_id,
  country,
  country_segment,
  country_recommended_action,

  event_count,
  active_days,
  sessions,
  item_views,
  cart_events,
  checkout_events,
  purchase_events,
  transactions,
  revenue,
  viewed_items,
  viewed_categories,

  first_event_ts,
  last_event_ts,
  days_since_last_seen,
  days_to_first_purchase,

  ROUND(events_per_session, 2) AS events_per_session,
  ROUND(item_views_per_session, 2) AS item_views_per_session,
  ROUND(user_view_to_cart_rate, 4) AS user_view_to_cart_rate,
  ROUND(user_cart_to_purchase_rate, 4) AS user_cart_to_purchase_rate,
  ROUND(user_checkout_to_purchase_rate, 4) AS user_checkout_to_purchase_rate,
  ROUND(user_aov, 2) AS user_aov,
  ROUND(revenue_per_session, 2) AS revenue_per_session,
  ROUND(purchase_intent_raw, 4) AS purchase_intent_raw,
  ROUND(hesitation_raw, 4) AS hesitation_raw,

  ROUND(event_count_pct_in_country, 4) AS event_count_pct_in_country,
  ROUND(engagement_pct_in_country, 4) AS engagement_pct_in_country,
  ROUND(intent_pct_in_country, 4) AS intent_pct_in_country,
  ROUND(value_pct_in_country, 4) AS value_pct_in_country,
  ROUND(hesitation_pct_in_country, 4) AS hesitation_pct_in_country,
  ROUND(recency_pct_in_country, 4) AS recency_pct_in_country,

  market_opportunity_weight,
  value_weight,
  intent_weight,
  engagement_weight,
  hesitation_weight,
  weighted_user_potential_score,

  CASE
    WHEN purchase_events > 0
      AND value_pct_in_country >= 0.80
      THEN 'VIP 구매 고객'

    WHEN purchase_events > 0
      THEN '구매 경험 고객'

    WHEN purchase_events = 0
      AND checkout_events > 0
      AND weighted_user_potential_score >= 60
      THEN '결제 직전 이탈 고객'

    WHEN purchase_events = 0
      AND cart_events > 0
      AND weighted_user_potential_score >= 60
      THEN '고잠재 장바구니 고객'

    WHEN purchase_events = 0
      AND item_views > 0
      AND engagement_pct_in_country >= 0.70
      AND intent_pct_in_country >= 0.50
      THEN '탐색 고관여 고객'

    WHEN purchase_events = 0
      AND recency_pct_in_country >= 0.70
      AND event_count_pct_in_country < 0.50
      THEN '신규 저관여 고객'

    WHEN weighted_user_potential_score >= 70
      THEN '고잠재 관찰 고객'

    ELSE '저우선순위 고객'
  END AS user_segment,

  CASE
    WHEN weighted_user_potential_score >= 75 THEN 'High'
    WHEN weighted_user_potential_score >= 45 THEN 'Medium'
    ELSE 'Low'
  END AS potential_grade,

  CASE
    WHEN purchase_events > 0
      AND value_pct_in_country >= 0.80
      THEN '국가 내 상위 매출 고객. 멤버십, 번들, 신상품 선공개 등 유지 전략 우선.'

    WHEN purchase_events > 0
      THEN '이미 구매 장벽을 넘은 고객. 재구매 쿠폰, 관련 상품 추천, 리뷰 요청 적합.'

    WHEN purchase_events = 0
      AND checkout_events > 0
      THEN '결제 단계까지 진입했으나 미구매. 배송비, 결제수단, 반품 안내를 강조한 리마케팅 적합.'

    WHEN purchase_events = 0
      AND cart_events > 0
      THEN '장바구니 의도가 확인된 고객. 한정 할인, 장바구니 리마인드, 베스트 리뷰 노출 적합.'

    WHEN purchase_events = 0
      AND item_views > 0
      AND engagement_pct_in_country >= 0.70
      THEN '탐색량이 국가 내 상위권인 고객. 비교 콘텐츠, 추천 상품, 인기 카테고리 안내 적합.'

    WHEN purchase_events = 0
      AND recency_pct_in_country >= 0.70
      THEN '최근 유입된 초기 고객. 브랜드/카테고리 인지도 콘텐츠 적합.'

    ELSE '전환 근거가 약함. 예산 투입 전 추가 행동 데이터 축적 필요.'
  END AS user_recommended_action
FROM `{{ project_id }}.{{ mart_dataset }}.user_country_features`;

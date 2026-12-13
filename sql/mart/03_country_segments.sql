-- Mart layer: rule-based country market segmentation.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.country_segments`
CLUSTER BY country_segment, country
AS
WITH features AS (
  SELECT *
  FROM `{{ project_id }}.{{ mart_dataset }}.country_features`
),
thresholds AS (
  SELECT
    APPROX_QUANTILES(users, 4)[OFFSET(2)] AS med_users,
    APPROX_QUANTILES(conversion_rate, 4)[OFFSET(2)] AS med_conversion_rate,
    APPROX_QUANTILES(view_to_cart_rate, 4)[OFFSET(2)] AS med_view_to_cart_rate,
    APPROX_QUANTILES(checkout_to_purchase_rate, 4)[OFFSET(2)] AS med_checkout_to_purchase_rate,
    APPROX_QUANTILES(aov, 4)[OFFSET(2)] AS med_aov,
    APPROX_QUANTILES(engagement_per_user, 4)[OFFSET(2)] AS med_engagement_per_user,
    APPROX_QUANTILES(revenue_per_user, 4)[OFFSET(2)] AS med_revenue_per_user,
    APPROX_QUANTILES(hesitation_score, 4)[OFFSET(2)] AS med_hesitation_score
  FROM features
)
SELECT
  f.*,
  CASE
    WHEN f.users >= t.med_users
      AND f.conversion_rate >= t.med_conversion_rate
      AND f.aov >= t.med_aov
      THEN '핵심 수익 시장'

    WHEN f.users >= t.med_users
      AND f.view_to_cart_rate >= t.med_view_to_cart_rate
      AND f.conversion_rate < t.med_conversion_rate
      THEN '관심 높지만 구매 낮은 시장'

    WHEN f.users >= t.med_users
      AND f.checkout_to_purchase_rate < t.med_checkout_to_purchase_rate
      THEN '결제 누수 시장'

    WHEN f.users < t.med_users
      AND f.conversion_rate >= t.med_conversion_rate
      AND f.aov >= t.med_aov
      THEN '소규모 고효율 시장'

    WHEN f.engagement_per_user >= t.med_engagement_per_user
      AND f.conversion_rate < t.med_conversion_rate
      THEN '탐색형 시장'

    ELSE '관찰 필요 시장'
  END AS country_segment,
  CASE
    WHEN f.users >= t.med_users
      AND f.conversion_rate >= t.med_conversion_rate
      AND f.aov >= t.med_aov
      THEN '광고 예산 확대, 리마케팅 강화, 베스트셀러 노출 확대'

    WHEN f.users >= t.med_users
      AND f.view_to_cart_rate >= t.med_view_to_cart_rate
      AND f.conversion_rate < t.med_conversion_rate
      THEN '배송비/결제수단/가격 장벽 점검, 리뷰·반품 정보 강화'

    WHEN f.users >= t.med_users
      AND f.checkout_to_purchase_rate < t.med_checkout_to_purchase_rate
      THEN '체크아웃 UX, 현지 결제수단, 배송 안내 문구 개선'

    WHEN f.users < t.med_users
      AND f.conversion_rate >= t.med_conversion_rate
      AND f.aov >= t.med_aov
      THEN '소액 테스트 캠페인, 현지 타겟 키워드 확장'

    WHEN f.engagement_per_user >= t.med_engagement_per_user
      AND f.conversion_rate < t.med_conversion_rate
      THEN '상품 비교표, 추천 영역, 리뷰 콘텐츠 강화'

    ELSE '데이터 추가 수집 후 우선순위 재평가'
  END AS recommended_action
FROM features AS f
CROSS JOIN thresholds AS t;

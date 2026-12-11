# =============================================================
# 「R기반빅데이터분석의이해」 기말고사 대체 과제
# 제철소 가열로 가스 원단위 예측 및 조업 효율 개선
# 실행: Rscript term_project.R     (R 4.5.3, dplyr·tidyr·ggplot2·randomForest·gridExtra)
# 입력: 1단계에서 set.seed(20261211)로 모의 데이터를 새로 생성해
#       furnace_operation_sim_data.csv로 저장한다(같은 이름의 파일이 있으면 덮어씀)
# 출력: 표 1·2 수치, 연속 고원단위 구간, 변수 중요도, fig1·fig2 PNG
# =============================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(randomForest)
library(gridExtra)
library(ragg)

# -------------------------------------------------------------
# 1. 모의 데이터 생성
#    사내 가열로 공정 데이터는 보안 규정상 반출이 불가하므로,
#    실제 조업에서 쓰는 변수 구조(장입·추출 온도, 재로 시간, 버너 상태,
#    보열 대기, 생산량, 외기 온도)와 방향성(장입·외기 온도↑ 원단위↓,
#    재로 시간·버너 이상·보열 대기↑ 원단위↑)을 반영해 생성한다.
#    set.seed()로 같은 데이터를 언제든 재생성할 수 있다.
# -------------------------------------------------------------
set.seed(20261211)
n <- 1200

sim_df <- data.frame(
  Batch_ID       = sprintf("H%04d", 1:n),
  Steel_Grade    = sample(rep(c("SS", "AHSS", "STS"), times = c(509, 445, 246))),
  Charge_Temp    = round(pmin(pmax(rnorm(n, 1045, 26.4), 1000), 1090), 1),
  Target_Temp    = round(pmin(pmax(rnorm(n, 1238, 17.3), 1206.3), 1280), 1),
  Residence_Time = round(pmin(pmax(rgamma(n, shape = 16.8, scale = 10.2), 100), 300), 0),
  Ambient_Temp   = round(pmin(pmax(15.1 + 13 * sin(2 * pi * (1:n) / n) + rnorm(n, 0, 2.6),
                                   -2), 31.9), 1),
  Prod_Ton       = round(pmin(pmax(rnorm(n, 204.5, 17.4), 150), 246.9), 1)
)
sim_df$Burner_Status <- ifelse(runif(n) < 0.18, "Suboptimal", "Normal")
sim_df$Holding_Delay <- ifelse(runif(n) < 0.22, 1, 0)

# 가스 원단위(Nm3/톤): 주효과 + 비선형(장입 온도 곡률, 장기 재로) + 상호작용
#   (보열 대기 x 재로 시간, 버너 이상 x 보열 대기, STS x 추출 온도) + 잡음
sim_df$Gas_Unit <- with(sim_df,
    26.3
  - 0.070 * (Charge_Temp - 1045) + 0.00030 * (Charge_Temp - 1045)^2
  + 0.055 * (Target_Temp - 1238)
  + 0.020 * (Residence_Time - 171) + 0.15 * pmax(Residence_Time - 235, 0)
  - 0.040 * (Ambient_Temp - 15.1)
  - 0.010 * (Prod_Ton - 204.5)
  + ifelse(Steel_Grade == "AHSS", 0.6, ifelse(Steel_Grade == "STS", 1.6, 0))
  + ifelse(Burner_Status == "Suboptimal", 3.4, 0)
  + 7.4 * Holding_Delay
  + 0.050 * Holding_Delay * pmax(Residence_Time - 171, 0)
  - 0.030 * (Steel_Grade == "STS") * (Target_Temp - 1238)
  - 1.6 * (Burner_Status == "Suboptimal") * Holding_Delay
  + rnorm(n, 0, 0.65)
)
sim_df$Total_Gas_Nm3 <- round(sim_df$Gas_Unit * sim_df$Prod_Ton)      # 배치 총 사용량
sim_df$Gas_Unit      <- round(sim_df$Total_Gas_Nm3 / sim_df$Prod_Ton, 2)  # 원단위 재계산

# 실제 수집 누락을 가정한 결측치(장입 온도 7건, 외기 온도 8건)
sim_df$Charge_Temp[sample(n, 7)]  <- NA
sim_df$Ambient_Temp[sample(n, 8)] <- NA

write.csv(sim_df, "furnace_operation_sim_data.csv", row.names = FALSE)

# -------------------------------------------------------------
# 2. 데이터 불러오기 및 결측치 정제
# -------------------------------------------------------------
raw_df <- read.csv("furnace_operation_sim_data.csv", stringsAsFactors = TRUE)
colSums(is.na(raw_df))                    # 변수별 결측치 수
clean_df <- na.omit(raw_df)
clean_df <- clean_df[order(clean_df$Batch_ID), ]   # 배치 번호(시간 순) 정렬
cat("정제 전:", nrow(raw_df), " 정제 후:", nrow(clean_df), "\n")

# 표 1: 기초 통계량 (정제 전 1,200건 기준)
num_vars <- c("Charge_Temp", "Target_Temp", "Residence_Time", "Ambient_Temp",
              "Prod_Ton", "Total_Gas_Nm3", "Gas_Unit")
tab1 <- data.frame(
  var  = num_vars,
  na   = sapply(raw_df[num_vars], function(x) sum(is.na(x))),
  mean = round(sapply(raw_df[num_vars], mean, na.rm = TRUE), 2),
  sd   = round(sapply(raw_df[num_vars], sd,   na.rm = TRUE), 2),
  min  = round(sapply(raw_df[num_vars], min,  na.rm = TRUE), 2),
  med  = round(sapply(raw_df[num_vars], median, na.rm = TRUE), 2),
  max  = round(sapply(raw_df[num_vars], max,  na.rm = TRUE), 2))
print(tab1, row.names = FALSE)
write.csv(tab1, "tab1_stats.csv", row.names = FALSE)

# -------------------------------------------------------------
# 3. 사용자 정의 함수: 승온 이론 필요 열량 비율(%)
#    cp = 0.165 kcal/(kg·C), LNG 저위발열량 = 9.5 Mcal/Nm3
#    승온 필요 열량 / 투입 가스 열량 x 100 (배기·노체 손실 제외한 이론값)
# -------------------------------------------------------------
calc_thermal_eff <- function(c, t, g, cp = 0.165, lhv = 9.5) {
  round(cp * (t - c) / (g * lhv) * 100, 2)      # kcal/kg ÷ (Mcal/t = kcal/kg)
}

# -------------------------------------------------------------
# 4. 조건문으로 구간 분류, 고원단위 플래그 생성, 반복문으로 연속 구간 탐색
# -------------------------------------------------------------
clean_df <- clean_df %>%
  mutate(
    Thermal_Eff    = calc_thermal_eff(Charge_Temp, Target_Temp, Gas_Unit),
    High_Unit_Flag = ifelse(Gas_Unit >= 32, 1, 0),
    Op_Status      = ifelse(High_Unit_Flag == 1 | Burner_Status == "Suboptimal" |
                            Holding_Delay == 1, "Check_Needed", "Normal")
  )

# rle()로 고원단위 연속 구간 탐색
#   구간 수는 결측치 제거 후 완전사례 1,185건 기준으로 14개 구간·44개 배치이며,
#   결측 행을 포함한 원본 1,200건으로 세면 14개 구간·45개 배치가 된다
#   (결측이 있던 H0817이 포함된 구간이 4개에서 3개 배치로 줄어드는 차이).
#   결측으로 배치가 빠지면 번호가 뛰므로(예: H0816 -> H0818),
#   앞 행과 Batch_ID 번호 차이가 1일 때만 같은 구간으로 이어 붙인다.
batch_no <- as.numeric(sub("H", "", clean_df$Batch_ID))
gap      <- c(FALSE, diff(batch_no) != 1)      # 앞 배치와 번호가 끊긴 행
piece    <- cumsum(gap)                        # 번호가 이어진 덩어리 번호
seg_list <- lapply(split(seq_len(nrow(clean_df)), piece), function(ix) {
  r  <- rle(clean_df$High_Unit_Flag[ix])        # 덩어리 안에서만 연속 구간을 센다
  e  <- cumsum(r$lengths)
  k  <- which(r$values == 1 & r$lengths >= 3)
  if (length(k) == 0) return(NULL)
  data.frame(start_batch = clean_df$Batch_ID[ix][e[k] - r$lengths[k] + 1],
             end_batch   = clean_df$Batch_ID[ix][e[k]],
             length      = r$lengths[k])
})
alert_seg <- do.call(rbind, seg_list)
alert_seg <- data.frame(segment = seq_len(nrow(alert_seg)), alert_seg)
row.names(alert_seg) <- NULL
print(alert_seg)
cat("고원단위 배치:", sum(clean_df$High_Unit_Flag), "/", nrow(clean_df),
    " 연속 3개 이상 구간:", nrow(alert_seg),
    " 해당 배치:", sum(alert_seg$length), "\n")

# for 반복문으로 구간 수를 다시 세어 rle() 결과와 교차 확인
#   배치 번호가 끊긴 행(gap)에서도 streak를 0으로 끊어 rle()와 같은 기준을 쓴다
streak <- 0; seg_cnt <- 0
for (i in seq_len(nrow(clean_df))) {
  if (gap[i] || clean_df$High_Unit_Flag[i] == 0) {
    if (streak >= 3) seg_cnt <- seg_cnt + 1
    streak <- 0
  }
  if (clean_df$High_Unit_Flag[i] == 1) streak <- streak + 1
}
if (streak >= 3) seg_cnt <- seg_cnt + 1
cat("반복문 점검 구간 수:", seg_cnt, "\n")
stopifnot(seg_cnt == nrow(alert_seg))          # 두 방식의 구간 수가 같아야 한다

# -------------------------------------------------------------
# 5. 시간 순서 기준 학습/평가 분할 및 모델 적합
#    재로 시간·보열 대기·생산량은 장입 시점에 확정되는 계획값으로 가정
#    Total_Gas_Nm3(사후 집계), High_Unit_Flag·Thermal_Eff(결과 파생)는 제외
# -------------------------------------------------------------
train_df <- clean_df %>% filter(as.numeric(sub("H", "", Batch_ID)) <= 960)
test_df  <- clean_df %>% filter(as.numeric(sub("H", "", Batch_ID)) >  960)

model_formula <- Gas_Unit ~ Steel_Grade + Charge_Temp + Target_Temp +
                 Residence_Time + Ambient_Temp + Burner_Status + Holding_Delay + Prod_Ton

set.seed(42)
model_lm <- lm(model_formula, data = train_df)
model_rf <- randomForest(model_formula, data = train_df, ntree = 800,
                         nodesize = 2, mtry = 4, importance = TRUE)

test_df$pred_lm <- predict(model_lm, newdata = test_df)
test_df$pred_rf <- predict(model_rf, newdata = test_df)

# -------------------------------------------------------------
# 6. 성능 지표 계산: RMSE, MAE, R2, 고원단위 구간 RMSE
# -------------------------------------------------------------
get_metrics <- function(actual, predicted) {
  resid <- actual - predicted
  c(RMSE = sqrt(mean(resid^2)), MAE = mean(abs(resid)),
    R2 = 1 - sum(resid^2) / sum((actual - mean(actual))^2))
}

perf <- rbind(
  data.frame(model = "lm",           as.list(get_metrics(test_df$Gas_Unit, test_df$pred_lm))),
  data.frame(model = "randomForest", as.list(get_metrics(test_df$Gas_Unit, test_df$pred_rf)))
)
perf[, 2:4] <- lapply(perf[, 2:4], function(x) round(as.numeric(x), 4))
print(perf)

hi <- test_df$Gas_Unit >= 33
cat("고원단위(33 이상) 평가 배치:", sum(hi),
    " lm RMSE:", round(sqrt(mean((test_df$Gas_Unit[hi] - test_df$pred_lm[hi])^2)), 3),
    " rf RMSE:", round(sqrt(mean((test_df$Gas_Unit[hi] - test_df$pred_rf[hi])^2)), 3), "\n")

# 편향(평균 오차) 확인: 고원단위에서 lm이 실제값을 낮게 예측하는지
cat("고원단위 구간 평균 편향 lm:", round(mean(test_df$pred_lm[hi] - test_df$Gas_Unit[hi]), 3),
    " rf:", round(mean(test_df$pred_rf[hi] - test_df$Gas_Unit[hi]), 3), "\n")

# -------------------------------------------------------------
# 7. 그림 1: 실제값-예측값 산점도
# -------------------------------------------------------------
plot_df <- test_df %>%
  select(Gas_Unit, pred_lm, pred_rf) %>%
  pivot_longer(-Gas_Unit, names_to = "model", values_to = "pred") %>%
  mutate(model = factor(model, levels = c("pred_lm", "pred_rf"),
                        labels = c("선형 회귀모델 (lm)", "랜덤 포레스트 (randomForest)")))

p1 <- ggplot(plot_df, aes(x = Gas_Unit, y = pred, colour = model)) +
  geom_point(alpha = 0.7, size = 1.1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  scale_colour_manual(values = c("tomato", "turquoise3")) +
  facet_wrap(~ model) +
  labs(x = "실제 가스 원단위 (Nm3/톤)", y = "예측 가스 원단위 (Nm3/톤)") +
  theme_bw(base_family = "Noto Sans CJK KR", base_size = 9) + theme(legend.position = "none")
ggsave("fig1_pred_scatter.png", p1, width = 6.6, height = 2.5, dpi = 300)

# -------------------------------------------------------------
# 8. 그림 2: 변수 중요도 + 조건별 원단위 분포
# -------------------------------------------------------------
imp_df <- data.frame(Variable = rownames(importance(model_rf, type = 1)),
                     IncMSE   = importance(model_rf, type = 1)[, 1])
imp_df <- imp_df[order(-imp_df$IncMSE), ]
print(imp_df)
imp_df$Variable <- factor(imp_df$Variable, levels = rev(imp_df$Variable))

p2a <- ggplot(imp_df, aes(x = IncMSE, y = Variable)) +
  geom_col(fill = "grey40") +
  labs(x = "%IncMSE", y = NULL) +
  theme_bw(base_family = "Noto Sans CJK KR", base_size = 9)

clean_df$Cond_Group <- with(clean_df,
  ifelse(Burner_Status == "Suboptimal" & Holding_Delay == 1, "복합 이상",
  ifelse(Burner_Status == "Suboptimal", "버너 이상",
  ifelse(Holding_Delay == 1, "보열 대기", "정상 조업"))))
clean_df$Cond_Group <- factor(clean_df$Cond_Group,
                              levels = c("정상 조업", "버너 이상", "보열 대기", "복합 이상"))

cond_summary <- clean_df %>% group_by(Cond_Group) %>%
  summarise(n = n(), mean_unit = round(mean(Gas_Unit), 2),
            sd_unit = round(sd(Gas_Unit), 2), .groups = "drop")
print(cond_summary)

p2b <- ggplot(clean_df, aes(x = Cond_Group, y = Gas_Unit, fill = Cond_Group)) +
  geom_boxplot(alpha = 0.85, show.legend = FALSE, width = 0.6) +
  labs(x = NULL, y = "가스 원단위 (Nm3/톤)") +
  theme_bw(base_family = "Noto Sans CJK KR", base_size = 9)

agg_png("fig2_importance_condition.png", width = 6.6, height = 2.5, units = "in", res = 300)
grid.arrange(p2a, p2b, ncol = 2)
dev.off()

# -------------------------------------------------------------
# 9. 보고서에 쓰는 요약 수치
# -------------------------------------------------------------
print(summary(clean_df$Gas_Unit))
cat("sd:", round(sd(clean_df$Gas_Unit), 2), " 열효율 평균:", round(mean(clean_df$Thermal_Eff), 2), "\n")
print(table(clean_df$Steel_Grade)); print(table(clean_df$Burner_Status)); print(table(clean_df$Holding_Delay))
print(table(clean_df$Op_Status))
print(summary(model_lm)$r.squared)

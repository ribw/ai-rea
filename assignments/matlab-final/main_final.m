%% MATLAB프로그래밍 기말고사 대체 과제 - Part B3. 본인 데이터 분석
%  학번: 00000000 / 이름: [이름] / 스마트모빌리티학과
%
%  제출 폴더(이 파일, fill_missing.m, fit_trend.m, data_00000000.xlsx 가 함께 있는
%  폴더)에서 이 파일만 실행하면 ①~⑤ 가 모두 끝난다.
%
%    ① readmatrix 로 data_00000000.xlsx 를 읽어 t, v 를 1x31 행벡터로 만든다
%    ② vf = fill_missing(t, v, 'pchip')
%    ③ fit_trend(t, v, 2, 65), fit_trend(t, v, 3, 65)   (NaN 이 있는 원래 v 를 그대로)
%    ④ 결과를 안내문의 출력 형식대로 fprintf 로 출력 (채운 시각마다 한 줄)
%    ⑤ Figure 1개(subplot 3개)를 그리고 fig_00000000.fig 로 저장

clear; clc; close all;

%% ① 엑셀 데이터 읽기 : 1열 시간 t(s), 2열 속도 v(km/h), 빈 칸은 NaN
raw = readmatrix('data_00000000.xlsx');
t = raw(:, 1).';            % 31x1 -> 1x31 행벡터
v = raw(:, 2).';            % 31x1 -> 1x31 행벡터

%% ② 결측값 채우기 (pchip 보간, 앞뒤는 첫/마지막 유효값으로)
vf = fill_missing(t, v, 'pchip');

%% ③ 다항식 추세 맞추기 : NaN 이 있는 원래 v 를 그대로 넘긴다
[p2, R2_2, yq2] = fit_trend(t, v, 2, 65);
[p3, R2_3, yq3] = fit_trend(t, v, 3, 65);

%% ④ 결과 출력 (안내문 6쪽 출력 형식과 같은 문구·같은 순서)
nFill = sum(isnan(v));
fprintf('채운 개수: %d\n', nFill);

missing = find(isnan(v));           % 채운 시각만 한 줄씩
for k = 1:numel(missing)
    j = missing(k);
    fprintf('  t = %g s : %.1f km/h\n', t(j), vf(j));
end

fprintf('2차 R2: %.4f\n', R2_2);
fprintf('3차 R2: %.4f\n', R2_3);
fprintf('t=65 예측(2차): %.1f km/h\n', yq2);
fprintf('t=65 예측(3차): %.1f km/h\n', yq3);

%% ⑤ 그래프 : Figure 1개에 subplot 3개 -> fig_00000000.fig 로 저장
fig = figure('Name', 'MATLAB 기말과제 00000000', 'Color', 'w');
obs = ~isnan(v);                    % 측정값(NaN 제외)

% (1) 측정값 'o' + pchip 보간 곡선, 제목에 본인 학번
subplot(2, 2, 1);
plot(t(obs), v(obs), 'o', 'MarkerSize', 5, 'LineWidth', 1); hold on;
plot(t, vf, '-', 'LineWidth', 1.5);
hold off; grid on;
xlabel('시간 t (s)');
ylabel('속도 v (km/h)');
title('측정값과 pchip 보간 (학번 00000000)');
legend('측정값', 'pchip 보간', 'Location', 'southeast');

% (2) 측정값 'o' + 2차/3차 추세선 (0~60 s 촘촘히), 범례에 R2 표시
subplot(2, 2, 2);
tt = linspace(0, 60, 601);          % 0~60 s 를 촘촘하게
plot(t(obs), v(obs), 'o', 'MarkerSize', 5, 'LineWidth', 1); hold on;
plot(tt, polyval(p2, tt), '-', 'LineWidth', 1.5);
plot(tt, polyval(p3, tt), '--', 'LineWidth', 1.5);
hold off; grid on;
xlim([0 60]);
xlabel('시간 t (s)');
ylabel('속도 v (km/h)');
title('2차·3차 다항식 추세');
legend('측정값', ...
       sprintf('2차 (R^2 = %.4f)', R2_2), ...
       sprintf('3차 (R^2 = %.4f)', R2_3), ...
       'Location', 'southeast');

% (3) 소모 전력 지도 P = 0.05V + 0.0004V^2 + 0.9G (kW)
subplot(2, 2, [3 4]);
[V, G] = meshgrid(0:10:120, -6:1:6);    % V: 속도(km/h), G: 경사(%)
P = 0.05*V + 0.0004*V.^2 + 0.9*G;
surf(V, G, P);
colorbar;
xlabel('속도 V (km/h)');
ylabel('경사 G (%)');
zlabel('소모 전력 P (kW)');
title('소모 전력 지도 P = 0.05V + 0.0004V^2 + 0.9G');

savefig(fig, 'fig_00000000.fig');

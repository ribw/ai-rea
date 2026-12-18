%% C2 테스트 실행 스크립트 (B1·B2 자동 비교)
%  학번: 00000000 / [이름]
%
%  제출물은 아니고, Part C2 표의 [함수 실행 결과 | 일치 여부] 칸과
%  log_00000000.txt 의 테스트 기록을 만들기 위한 스크립트다.
%  각 테스트의 기대값은 손으로 계산한 값이므로, 실행 결과와 다르면 그 이유를 찾는다.
%
%  사용법 (main_final.m 을 먼저 실행한 뒤):
%     diary('log_00000000.txt'); main_final; test_cases; diary off

clear; clc;

fprintf('===== B1 : fill_missing 테스트 =====\n');

% T1 안내문 4쪽 예시 재현
got = fill_missing(0:5, [10 NaN 30 NaN 50 60], 'linear');
chk('T1 예시 그대로 (0:5, linear)', got, [10 20 30 40 50 60]);

% T2 앞/뒤 결측 + 원래 값은 반올림하지 않는지
got = fill_missing([0 1 2 3 4], [NaN 2.46 NaN 8.94 NaN], 'linear');
chk('T2 앞뒤 결측 + 소수 원래값 유지', got, [2.5 2.46 5.7 8.94 8.9]);

% T3 유효값이 1개뿐인 경우
got = fill_missing(0:4, [NaN NaN 3.14 NaN NaN], 'linear');
chk('T3 유효값 1개', got, [3.1 3.1 3.14 3.1 3.1]);

% T4 유효값이 하나도 없는 경우
got = fill_missing(0:3, [NaN NaN NaN NaN], 'linear');
chk('T4 유효값 0개 (v 그대로)', got, [NaN NaN NaN NaN]);

% T5 pchip + 앞뒤 결측 (유효점이 직선 위라 손으로 계산 가능)
got = fill_missing([0 1 2 3 4 5], [NaN 10 NaN 20 NaN NaN], 'pchip');
chk('T5 pchip 앞뒤 결측', got, [10 10 15 20 20 20]);

% T6 열벡터로 넣어도 열벡터로 돌려주는지 (자동채점 입력 형태)
col = fill_missing([0; 1; 2], [NaN; 4; NaN], 'linear');
fprintf('%-45s size = %dx%d, 값 = [%g; %g; %g] -> %s\n', 'T6 열벡터 입력', ...
        size(col, 1), size(col, 2), col(1), col(2), col(3), ...
        pass(isequal(size(col), [3 1]) && isequal(col, [4; 4; 4])));

fprintf('\n===== B2 : fit_trend 테스트 =====\n');

% T1 안내문 5쪽 예시 (C1(b) 와 같은 데이터)
[p, R2, yq] = fit_trend([0 1 2 3], [1 3 4 8], 1, 4);
chk('T1 예시 p (2.2, 0.7)', p, [2.2 0.7]);
chk('T1 예시 R2 (0.9308)', R2, 0.9308, 1e-12);
chk('T1 예시 yq (x=4 -> 9.5)', yq, 9.5);

% T2 NaN 이 섞인 데이터 (NaN 점만 빠지고 나머지는 직선 위)
[p, R2, yq] = fit_trend([0 1 2 3 4], [1 NaN 5 7 NaN], 1, 5);
chk('T2 NaN 제거 후 p', p, [2 1]);
chk('T2 NaN 제거 후 R2', R2, 1, 1e-12);
chk('T2 NaN 제거 후 yq (x=5 -> 11)', yq, 11);

% T3 유효점 개수 <= n 이면 p=[], R2=NaN, yq=NaN
[p, R2, yq] = fit_trend([0 1 2], [1 2 4], 3, [1 2]);
fprintf('%-45s p = [%s], R2 = %s, yq = [%s] -> %s\n', 'T3 유효점 3개로 3차 (불가)', ...
        num2str(p), num2str(R2), num2str(yq), ...
        pass(isempty(p) && isnan(R2) && all(isnan(yq)) && isequal(size(yq), [1 2])));

% T4 모든 y 가 같은 값이면 SStot = 0 -> R2 = 1
[p, R2, yq] = fit_trend([0 1 2 3], [5 5 5 5], 1, 2);
chk('T4 상수 y 의 p (기울기 0)', p, [0 5]);
chk('T4 상수 y 의 R2 = 1', R2, 1, 1e-12);
chk('T4 상수 y 의 yq', yq, 5);

% T5 2차식 데이터에 2차 추세 -> R2 = 1
[p, R2, yq] = fit_trend([0 1 2 3], [1 2 5 10], 2, 4);
chk('T5 2차 데이터의 p', p, [1 0 1]);
chk('T5 2차 데이터의 R2 = 1', R2, 1, 1e-12);
chk('T5 2차 데이터의 yq (x=4 -> 17)', yq, 17);

fprintf('\n테스트 끝.\n');

%% ------------------------------------------------------------------
function chk(name, got, want, tol)
% 실행 결과(got)와 손으로 구한 기대값(want)을 비교해 한 줄로 출력한다
if nargin < 4
    tol = 1e-9;
end
got  = got(:);
want = want(:);
ok = (numel(got) == numel(want)) && ...
     all(abs(got - want) < tol | (isnan(got) & isnan(want)));
fprintf('%-45s 실행 [%s] / 기대 [%s] -> %s\n', name, ...
        strjoin(cellstr(num2str(got, '%.6g')), ' '), ...
        strjoin(cellstr(num2str(want, '%.6g')), ' '), pass(ok));
end

function s = pass(ok)
if ok
    s = '일치';
else
    s = '불일치';
end
end

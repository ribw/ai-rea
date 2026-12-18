%% Part A 확인용 스크립트 (손계산 결과를 MATLAB 으로 확인)
%  학번: 00000000 / [이름]
%
%  제출물은 아니고, 보고서 Part A 의 [예측 | 실행 결과 | 일치 여부] 표를 채우기 위한
%  확인용 스크립트다. 안내문 2~3쪽의 코드를 그대로 실행하고 손계산 값과 비교한다.
%
%  실행 : 이 파일을 작업 폴더에서 실행 (Part A1, A2, A3 ①~⑤)

clear; clc; close all;

%% ===================== A1. 미분과 적분 =====================
syms x
f   = x^3 - 6*x^2 + 9*x + 1;
df  = diff(f, x);
d2f = diff(f, x, 2);
crit = solve(df == 0, x);              % 임계점

fprintf('===== A1 =====\n');
fprintf('f(x)      = %s\n', char(f));
fprintf('f''(x)     = %s\n', char(df));
fprintf('f''''(x)    = %s\n', char(d2f));
fprintf('임계점     x = %s\n', mat2str(double(crit).', 6));

for k = 1:numel(crit)
    xc = double(crit(k));
    yc = double(subs(f, x, xc));
    cc = double(subs(d2f, x, xc));
    if cc < 0
        kind = '극대 (f'''' < 0)';
    elseif cc > 0
        kind = '극소 (f'''' > 0)';
    else
        kind = '판정 불가 (f'''' = 0)';
    end
    fprintf('  x = %g : f = %g, f'''' = %g  ->  %s\n', xc, yc, cc, kind);
end

I1 = int(f, x, 0, 3);                  % 0~3 정적분
fprintf('int_0^3 f dx = %s (= %.4f)\n', char(I1), double(I1));

% 0 <= x <= 4 그래프 + 극대점/극소점 마커
figure('Name', 'A1 f(x)');
fplot(f, [0 4], 'LineWidth', 1.5); hold on; grid on;
xc = double(crit);
yc = double(subs(f, x, xc));
plot(xc, yc, 'ro', 'MarkerSize', 9, 'MarkerFaceColor', 'r');
for k = 1:numel(xc)
    if double(subs(d2f, x, xc(k))) < 0
        text(xc(k) + 0.08, yc(k) + 0.9, sprintf('극대 (%g, %g)', xc(k), yc(k)));
    else
        text(xc(k) + 0.08, yc(k) - 1.4, sprintf('극소 (%g, %g)', xc(k), yc(k)));
    end
end
xlabel('x'); ylabel('f(x)');
title('A1: f(x) = x^3 - 6x^2 + 9x + 1');

%% ===================== A2. 라플라스 변환 =====================
syms s t
Fa = laplace(exp(-2*t)*sin(3*t), t, s);        % (a)
Fb = laplace(1 - cos(2*t), t, s);              % (b)
fc = ilaplace((s + 5)/(s^2 + 3*s + 2), s, t);  % (c) 역변환

fprintf('\n===== A2 =====\n');
fprintf('(a) L{e^{-2t} sin(3t)} = %s\n', char(simplify(Fa)));
fprintf('(b) L{1 - cos(2t)}    = %s\n', char(simplify(Fb)));
fprintf('(c) f(t)              = %s\n', char(simplify(fc)));

% 손계산 식과의 차이 (0 이면 같은 식)
fprintf('\n[손계산과 비교] simplify(MATLAB - 손계산) = 0 이면 일치\n');
fprintf('(a) 차이 = %s\n', char(simplify(Fa - 3/(s^2 + 4*s + 13))));
fprintf('(b) 차이 = %s\n', char(simplify(Fb - 4/(s*(s^2 + 4)))));
fprintf('(c) 차이 = %s\n', char(simplify(fc - (4*exp(-t) - 3*exp(-2*t)))));

%% ===================== A3. 실행 전 예측 확인 =====================
fprintf('\n===== A3 =====\n');

% ③ 이 x(심볼릭)를 쓰므로 ① ② ③ 을 먼저 실행한다
fprintf('--- ① ---\n');
p = polyfit([0 1 2], [1 3 7], 2);
disp(round(p))

fprintf('--- ② ---\n');
v = interp1([1 2 3], [10 20 40], [2.5 4]);   %#ok<NASGU>
disp(v)

fprintf('--- ③ ---\n');
d = diff(x^3 + 2*x, 2);
disp(d)

% ④ 부터는 x 를 숫자 벡터로 다시 쓰므로 심볼릭 x 를 지운다
clear x

fprintf('--- ④ ---\n');
x = linspace(0, 10, 5);
disp(x(2))

fprintf('--- ⑤ ---\n');
x = 3;
y = double_it(x);
disp([x y])

%% ------------------------------------------------------------------
function y = double_it(x)
% 함수 안에서 x 를 바꿔도 호출한 쪽 x 는 바뀌지 않는다 (값에 의한 전달)
    x = 2 * x;
    y = x + 1;
end

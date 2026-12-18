function [p, R2, yq] = fit_trend(x, y, n, xq)
%FIT_TREND  산점도에 n 차 다항식 추세를 맞추고 결정계수 R2 와 예측값을 돌려준다.  (Part B2)
%
%   [p, R2, yq] = fit_trend(x, y, n, xq)
%
%   입력
%     x  : 설명변수 벡터 (NaN 허용)
%     y  : 응답변수 벡터 (NaN 허용)
%     n  : 다항식 차수
%     xq : 예측할 위치 (스칼라 또는 벡터)
%
%   출력
%     p  : polyfit 이 돌려준 다항식 계수 (내림차순)
%     R2 : 결정계수 = 1 - SSres/SStot (소수 넷째 자리까지 반올림)
%     yq : polyval(p, xq) 로 계산한 예측값 (xq 와 같은 크기)
%
%   처리 규칙
%     1) x 또는 y 가 NaN 인 점은 빼고 polyfit 으로 n 차 다항식을 맞춘다.
%     2) SSres = sum((y - yhat).^2), SStot = sum((y - mean(y)).^2), yhat = polyval(p, x)
%     3) SStot = 0 (모든 y 가 같은 값) 이면 R2 = 1
%     4) 유효한 점 개수가 n 이하이면 p = [], R2 = NaN, yq = NaN (xq 와 같은 크기)

% yq 는 언제나 xq 와 같은 크기로 돌려준다 (xq 가 스칼라면 1x1)
xqSize = size(xq);

% (1) x 또는 y 가 NaN 인 점 제거
xv = x(:).';
yv = y(:).';
keep = ~isnan(xv) & ~isnan(yv);
xv = xv(keep);
yv = yv(keep);

% (4) 유효한 점이 n 개 이하이면 다항식을 정할 수 없다
if numel(xv) <= n
    p  = [];
    R2 = NaN;
    yq = NaN(xqSize);
    return;
end

p = polyfit(xv, yv, n);

% (2) 결정계수 직접 계산 (corrcoef, fitlm 사용 금지)
yhat = polyval(p, xv);
SSres = sum((yv - yhat).^2);
SStot = sum((yv - mean(yv)).^2);

if SStot == 0
    R2 = 1;                                  % (3) 모든 y 가 같은 값
else
    R2 = round(1 - SSres / SStot, 4);
end

yq = reshape(polyval(p, xq(:).'), xqSize);

end

function vf = fill_missing(t, v, method)
%FILL_MISSING  시계열 결측값(NaN)을 보간으로 채운다.  (Part B1)
%
%   vf = fill_missing(t, v, method)
%
%   입력
%     t      : 시간 벡터 (1xN)
%     v      : 측정값 벡터 (1xN), 결측은 NaN
%     method : 'linear' | 'spline' | 'pchip'  (interp1 보간 방법)
%
%   출력
%     vf     : NaN 을 채운 결과 (입력 v 와 같은 모양)
%
%   처리 규칙
%     1) NaN 이 아닌 원래 값은 반올림하지 않고 그대로 둔다.
%     2) 두 유효값 사이의 NaN 은 interp1(유효 t, 유효 v, 그 시각, method) 로 채운다.
%     3) 첫 유효값보다 앞의 NaN 은 첫 유효값으로, 마지막 유효값보다 뒤의 NaN 은
%        마지막 유효값으로 채운다. (외삽하지 않는다)
%     4) 새로 채운 값만 소수 첫째 자리까지 반올림한다. (원래 값은 그대로)
%     5) 유효값이 1개뿐이면 모든 NaN 을 그 값으로 채우고,
%        유효값이 하나도 없으면 v 를 그대로 돌려준다.

if nargin < 3
    method = 'linear';
end

% 행/열 어느 쪽으로 들어와도 계산은 행벡터로 하고, 반환은 입력 v 와 같은 모양으로
wasColumn = (size(v, 1) > 1) && (size(v, 2) == 1);
t  = t(:).';
v  = v(:).';
vf = v;

valid = ~isnan(v);

% (5) 유효값이 하나도 없는 경우 : v 를 그대로 반환
if ~any(valid)
    if wasColumn
        vf = vf(:);
    end
    return;
end

% (5) 유효값이 1개뿐인 경우 : 모든 NaN 을 그 값으로 (채운 값이므로 반올림)
if nnz(valid) == 1
    only = find(valid, 1);
    vf(~valid) = round(v(only), 1);
    if wasColumn
        vf = vf(:);
    end
    return;
end

% 유효한 점만 모아 t 기준으로 정렬 (interp1 은 단조 증가하는 xq 를 전제로 한다)
tv = t(valid);
vv = v(valid);
[tv, order] = sort(tv);
vv = vv(order);

% NaN 위치를 하나씩 채운다
idx = find(~valid);
for k = 1:numel(idx)
    j = idx(k);
    if isnan(t(j))
        vf(j) = NaN;                        % 시각 자체가 없는 칸은 채울 수 없음
    elseif t(j) < tv(1)
        vf(j) = round(vv(1), 1);            % (3) 앞쪽 : 첫 유효값
    elseif t(j) > tv(end)
        vf(j) = round(vv(end), 1);          % (3) 뒤쪽 : 마지막 유효값
    else
        % (2) 두 유효값 사이 : 그 시각에서의 보간값, (4) 채운 값만 반올림
        vf(j) = round(interp1(tv, vv, t(j), method), 1);
    end
end

if wasColumn
    vf = vf(:);
end

end

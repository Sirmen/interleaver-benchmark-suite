function s = calc_spanmean_invperm(perm)
%CALC_SPANMEAN_INVPERM  Mean per-symbol L1 span, on the scale of sqrt(2N).
%
%   s = calc_spanmean_invperm(perm)
%
%       s = mean_i S(i) / sqrt(2N),   S(i) = min_{j~=i} |i-j| + |perm(i)-perm(j)|
%
% The mean of the span histogram Garzon Bohorquez et al. (IEEE Trans.
% Broadcast. 2014, Fig. 9) design on; its minimum is S_new. Divided by
% sqrt(2N), Crozier's bound on S_new, so values are comparable across
% lengths. Symbol in the paper: S_avg.
   [~, s] = calc_span_profile_invperm(perm);
end

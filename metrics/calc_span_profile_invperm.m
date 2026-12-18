function [snewMult, spanMean, Snew] = calc_span_profile_invperm(perm)
%CALC_SPAN_PROFILE_INVPERM  Per-symbol L1 span: its multiplicity and mean.
%
%   [snewMult, spanMean, Snew] = calc_span_profile_invperm(perm)
%
% Shared helper behind calc_snewmult_invperm and calc_spanmean_invperm (call
% those for one metric; metric_scorecard takes both from one sweep). The span
% of symbol i is the L1 distance to its nearest neighbour in the permutation
% plot,
%
%       S(i) = min_{j ~= i} ( |i - j| + |perm(i) - perm(j)| ),
%
% whose minimum over i is S_new (Crozier [27]; the minimum cycle length of
% Popovski et al. [59]). Garzon Bohorquez et al. (IEEE Trans. Broadcast.
% 2014, eq. 1-2) design DVB-T2 channel interleavers on S(i) itself: maximise
% the minimum and minimise its MULTIPLICITY, the number of symbols attaining
% it ([1] uses the same tie-break). Two summaries of S(i) are returned:
%
%   snewMult = #{i : S(i) = S_new} / N    the multiplicity, as a share of N
%   spanMean = mean_i S(i) / sqrt(2N)     the mean span, on the scale of the
%                                         Crozier bound
%
% Snew is returned as a check against calc_snew_invperm (must be equal).
%
% THE SWEEP MUST NOT USE A FIXED WINDOW (same rule as calc_snew_invperm):
% a pair at index distance d contributes at least d + 1, so d grows while it
% can still improve the LARGEST per-symbol span found so far, not the
% smallest. O(N * max_i S(i)).
   p = double(perm(:)).';
   N = numel(p);
   snewMult = NaN; spanMean = NaN; Snew = NaN;
   if N < 2, return; end
   best = inf(1, N);
   d = 1;
   while d < N && d < max(best)
      v = d + abs(p(1+d:end) - p(1:end-d));
      best(1:end-d) = min(best(1:end-d), v);
      best(1+d:end) = min(best(1+d:end), v);
      d = d + 1;
   end
   Snew     = min(best);
   snewMult = sum(best == Snew) / N;
   spanMean = mean(best) / sqrt(2 * N);
end

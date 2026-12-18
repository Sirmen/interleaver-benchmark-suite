function [failCW, excessLoad] = calc_overload_invperm(perm, B, n, t)
%CALC_OVERLOAD_INVPERM  Graded design-time failure statistics of a burst.
%
%   [failCW, excessLoad] = calc_overload_invperm(perm, B, n, t)
%
% Shared one-pass helper behind calc_excessload_invperm and
% calc_failcw_invperm (call those for one metric; this file returns both
% from the same sweep, which metric_scorecard uses). Both are (n,t)-aware and
% a priori: every start position of one contiguous burst of B symbols is
% evaluated, as for overT, and no channel is sampled. Scalar B only.
%
%   failCW     = E_s[ #{k : e_k(s) > t} ] / floor(B/(t+1))
%                the expected number of codewords a burst drives over
%                capacity, as a share of the most it could. The design-time
%                counterpart of V_ECC, which counts the same codewords on a
%                realized pattern. overT only records whether ANY codeword
%                fails; this records how many.
%
%   excessLoad = E_s[ sum_k max(0, e_k(s) - t) ] / B
%                the share of a burst's errors that lands beyond the
%                capacity of the codeword it hits. Zero exactly when overT is
%                zero, but graded above it.
%
% Same sliding window and conventions as designMetricScore: gather
% permutation, codeword of source symbol p is ceil(p/n), bursts do not wrap,
% s = 1 .. N-B+1, NaN when B >= N. O(N).
   p = double(perm(:)).';
   N = numel(p);
   failCW = NaN; excessLoad = NaN;
   if B >= N || N < 2 || n < 1, return; end
   cw  = ceil(p / n);
   K   = max(cw);
   cnt = zeros(1, K);
   nOver = 0; excess = 0;
   for j = 1:B
      c = cw(j); o = cnt(c); v = o + 1; cnt(c) = v;
      if o == t, nOver = nOver + 1; end
      excess = excess + max(0, v - t) - max(0, o - t);
   end
   nPos = N - B + 1;
   accF = nOver; accE = excess;
   for s = 2:nPos
      c = cw(s-1); o = cnt(c); v = o - 1; cnt(c) = v;
      if o == t + 1, nOver = nOver - 1; end
      excess = excess + max(0, v - t) - max(0, o - t);
      c = cw(s+B-1); o = cnt(c); v = o + 1; cnt(c) = v;
      if o == t, nOver = nOver + 1; end
      excess = excess + max(0, v - t) - max(0, o - t);
      accF = accF + nOver; accE = accE + excess;
   end
   failCW     = (accF / nPos) / max(1, floor(B / (t + 1)));
   excessLoad = (accE / nPos) / B;
end

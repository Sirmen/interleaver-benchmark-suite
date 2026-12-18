function x = calc_excessload_invperm(perm, B, n, t)
%CALC_EXCESSLOAD_INVPERM  Share of a burst's errors beyond codeword capacity.
%
%   x = calc_excessload_invperm(perm, B, n, t)
%
%       excessLoad(B) = E_s[ sum_k max(0, e_k(s) - t) ] / B
%
% e_k(s) is the number of symbols of codeword k (source symbols
% (k-1)n+1 .. kn) that a contiguous burst of B transmitted symbols starting
% at s corrupts; s runs over all N-B+1 start positions, no channel is
% sampled. Zero exactly when no burst position drives a codeword over t
% (overT = 0), graded above it. (n,t)-aware, a priori.
%
% B may be a vector: the value is then the mean over its entries. The paper
% reports the mean over the declared burst set B = n*[1 2 4 8 12 16 24],
%
%       x = calc_excessload_invperm(perm, n*[1 2 4 8 12 16 24], n, t)
%
% which removes the choice of a single B. Entries with B >= N give NaN and
% are left out of the mean.
%
% Gather permutation (interleaved position i carries source symbol
% perm(i)). One O(N) pass per B, shared with calc_failcw_invperm through
% calc_overload_invperm.
   v = nan(1, numel(B));
   for b = 1:numel(B)
      [~, v(b)] = calc_overload_invperm(perm, B(b), n, t);
   end
   v = v(isfinite(v));
   if isempty(v), x = NaN; else, x = mean(v); end
end

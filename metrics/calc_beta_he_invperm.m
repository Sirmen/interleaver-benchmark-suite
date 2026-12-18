function beta = calc_beta_he_invperm(perm)
%CALC_BETA_HE_INVPERM  Edge-effect factor of He et al. (2013), normalized.
%
%   beta = calc_beta_he_invperm(perm)
%
% H. He, M. Tian, Z. Wang, D. Yang, W. Zhang, "Simple metrics for turbo code
% interleavers", IU-JEEE 12(1):1431-1435, eq. (8): beta = min_i (K - i + K -
% f(i)) with 0-based indices, the smallest summed distance of a symbol and its
% permuted position from the END of the block. Written 1-based and divided by
% N so it lies in (0, 1]:
%
%       beta = (2N + 2 - max_i (i + perm(i))) / N
%
% i + perm(i) is the same set for perm and its inverse, so the direction of
% the permutation does not matter. Designed for trellis termination of a
% turbo code; scored in the framework paper as a literature quantity.
   p = double(perm(:)).';
   N = numel(p);
   if N < 1, beta = NaN; return; end
   beta = (2*N + 2 - max((1:N) + p)) / N;
end

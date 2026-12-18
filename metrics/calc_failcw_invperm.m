function x = calc_failcw_invperm(perm, B, n, t)
%CALC_FAILCW_INVPERM  Expected share of codewords a burst drives over capacity.
%
%   x = calc_failcw_invperm(perm, B, n, t)
%
%       failCW(B) = E_s[ #{k : e_k(s) > t} ] / floor(B/(t+1))
%
% the expected number of codewords a contiguous burst of B symbols pushes
% over the correction capacity t, as a share of the most it could. The
% design-time counterpart of V_ECC. B may be a vector (mean over its
% entries), as in calc_excessload_invperm.
%
% Scored and discarded in the framework paper (unstable across lengths,
% like V_ECC itself); kept in the library for other uses.
   v = nan(1, numel(B));
   for b = 1:numel(B)
      v(b) = calc_overload_invperm(perm, B(b), n, t);
   end
   v = v(isfinite(v));
   if isempty(v), x = NaN; else, x = mean(v); end
end

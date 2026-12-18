function m = calc_snewmult_invperm(perm)
%CALC_SNEWMULT_INVPERM  Multiplicity of the minimum L1 span (S_new).
%
%   m = calc_snewmult_invperm(perm)
%
%       m = #{ i : S(i) = S_new } / N,   S(i) = min_{j~=i} |i-j| + |perm(i)-perm(j)|
%
% The share of symbols whose nearest neighbour in the permutation plot sits
% at the minimum span. Interleaver designs with equal S_new are separated by
% it: Garzon Bohorquez, Abdel Nour, Douillard, IEEE Trans. Broadcast. 60(4),
% 2014, eq. (1)-(2) ("their respective multiplicity ... should be
% minimized"); Popovski, Kocarev, Risteski, IEEE Commun. Lett. 8(7), 2004,
% eq. (3), count the minimizing PAIRS instead (Lambda). Lower is better.
% Symbol in the paper: Lambda_S.
   m = calc_span_profile_invperm(perm);
end

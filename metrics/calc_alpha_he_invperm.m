function a = calc_alpha_he_invperm(perm)
%CALC_ALPHA_HE_INVPERM  The alpha metric of He et al. (2013): D ln S.
%
%   a = calc_alpha_he_invperm(perm)
%
% H. He, M. Tian, Z. Wang, D. Yang, W. Zhang, "Simple metrics for turbo code
% interleavers", IU-JEEE 12(1):1431-1435, eq. (5): alpha = D ln S, the
% dispersion times the log of the spread. D is the dispersion gamma of
% Takeshita and Costello (calc_dispersion_invperm) and S the L1 spread S_new
% (calc_snew_invperm). He et al. take S with circular distances; the linear
% S_new is used here, as everywhere in the suite. The normalisation of D does
% not move a within-length rank.
   a = calc_dispersion_invperm(perm) * log(calc_snew_invperm(perm));
end

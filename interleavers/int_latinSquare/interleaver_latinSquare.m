function [vectorInterleaved, permutation, L, K, erM] = interleaver_latinSquare(vectorIn, maxExtensionPercentage)
% R.Tanju Sirmen - 2024
%INTERLEAVER_LATINSQUARE  Latin-square interleaver.
%   Pads the frame to the next perfect square K^2, permutes using a Latin
%   square of order K, then keeps only the positions that map inside the
%   original N - so the OUTPUT IS EXACTLY N SYMBOLS LONG and no padding is
%   transmitted.
%
%   CONVENTION: vectorInterleaved = vectorIn(permutation)  (gather index).
%
% THE SQUARE IS A DECLARED PARAMETER, NOT A PUBLISHED ONE (2026)
% ---------------------------------------------------------------------------
% No publication defines a single Latin square for one-dimensional
% interleaving; the square is a free design choice, and it moves the metrics
% a great deal (N = 1200: giniLoad 0.391 with the square below, 0.573 with the
% plain cyclic square L(r,c) = (r+c-2) mod K + 1). The benchmark therefore
% declares its square (Table 1, tier BD):
%
%   order        K = ceil(sqrt(N)), the K^2 permutation pruned to the N
%                positions that fall inside the frame;
%   column 1     the identity 1..K;
%   column c     the identity cyclically shifted by s(c-1), with
%                s = -1, +1, -2, +2, -3, +3, ...  (alternating shifts),
%                i.e. L(r,c) = mod(r - 1 - s(c-1), K) + 1.
%
% The square used to come from a third-party helper (createLatinSquare.m,
% style 1). It is generated here instead, by local_alternatingSquare below,
% which returns the identical matrix at every order: checked for K = 1..400
% and on the full permutation for N = 1..6000 and every campaign length, so
% no released permutation changes.
%
% NOTE ON THE EXTENSION GUARD (2026) - kept, but understand what it does.
% ---------------------------------------------------------------------------
% The guard below rejects the frame when K^2 overshoots N by more than
% maxExtensionPercentage. But K^2 is an INTERNAL working length: the
% validIndices step removes every padded position afterwards, and because the
% Latin-square map is a bijection on 1..K^2, exactly N positions survive. The
% transmitted length is always N - this method never costs the channel a single
% extra symbol, and its bandwidth efficiency BE is 1.0 regardless of what the
% guard is set to.
%
% So the guard bounds MEMORY AND BUILD COST, not rate. It is retained because a
% large K^2/N ratio is real work for no benefit, and because removing it would
% silently change which N the sweep reports for this method (lengths just above
% a perfect square currently drop out). Do not present this guard in the paper
% as a rate penalty - it is not one. Contrast with `matrix`, `spiral` and
% `helical`, where the padding IS transmitted and BE < 1.
try
   erM = ""; vectorInterleaved = []; permutation = []; L=0; K=0;
   
   % control & correct shape of data to be 1xN
   [failed, vectorIn] = controlCorrectShape_1N(vectorIn);
   if failed 
      erM = strcat("interleaver_latinSquare: Data shape error: (", num2str(size(vectorIn)), ") Must be (1xN)");
      error(erM)
   end

   N = length(vectorIn);
   
   % Find smallest square matrix that can contain the data
   K = ceil(sqrt(N));
   paddedLength = K^2;
   
   if paddedLength > (N * (1+maxExtensionPercentage))
      % Bounds the internal K^2 working buffer, NOT the transmitted length -
      % see the header note. Transmitted length is always exactly N.
      erM = strcat("interleaver_latinSquare: Size-adjusted-N error: (", num2str(N), ")");
      return
   end
   
   L = paddedLength/K;
   
   % % Pad with NaN values (will be removed later)
   % vectorInPadded = [vectorIn, NaN(1, paddedLength - N)];
   % Pad with 0 values (will be removed later)
   vectorInPadded = [vectorIn, zeros(1, paddedLength - N)];
   
   % Latin square of order K with alternating cyclic column shifts (header)
   latinSquare = local_alternatingSquare(K);
   
   % Generate permutation from Latin square (column-major order)
   permutation = zeros(1, paddedLength);
   for col = 1:K
      for row = 1:K
         originalPos = (col-1)*K + row;
         newPos = (row-1)*K + latinSquare(row,col);
         permutation(originalPos) = newPos;
      end
   end
   
   % Apply permutation to padded data
   vectorInterleavedPadded = vectorInPadded(permutation);
   
   % Remove padding (keep only original data positions)
   % Keep only the positions whose source index falls inside the original N.
   % Since permutation is a bijection on 1..K^2, exactly N of them do, and the
   % surviving values form a permutation of 1..N.
   validIndices = permutation <= N;
   vectorInterleaved = vectorInterleavedPadded(validIndices);
   permutation = permutation(validIndices);

   if ~isUnique(permutation)
      erM = strcat('\tLatin Square Interleaving Permutation Error:\n', num2str(unique(permutation))," N:",num2str(N));
      return
   end
    
   % Ensure outputs are row vectors
   if iscolumn(vectorInterleaved)
      vectorInterleaved = vectorInterleaved';
   end
   if iscolumn(permutation)
      permutation = permutation';
   end

catch ME
   erM = sprintf('%s Line %d: %s', ME.stack(1).name, ME.stack(1).line, ME.message);
end % catch
end

function Lsq = local_alternatingSquare(K)
% Column 1 is the identity; column c is the identity cyclically shifted by
% s(c-1) with s = -1, +1, -2, +2, ... ; entries in 1..K.
   j = 1:K-1;
   s = [0, (-1).^j .* ceil(j / 2)];
   r = (0:K-1).';
   Lsq = mod(bsxfun(@minus, r, s), K) + 1;
end

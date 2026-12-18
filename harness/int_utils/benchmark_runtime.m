function T = benchmark_runtime(methods, lengths, opts)
%BENCHMARK_RUNTIME  Construction time per interleaver, measured properly.
%
%   T = benchmark_runtime
%   T = benchmark_runtime({'S','drp','goldenRP','multiDim'})
%   T = benchmark_runtime(methods, lengths, struct('reps', 31))
%
% WHY A SEPARATE BENCHMARK AND NOT THE SWEEP'S OWN TIMING
% ---------------------------------------------------------------------------
% The sweep accumulates interleaveTime_sum per method around each call in
% interleave_all_pc. Those numbers cannot support a complexity claim, for a
% reason that has nothing to do with any one method: the sweep serves
% permutations from the precomputed table, so on a table hit the timed region
% is a containers.Map lookup plus one vector index - identical work whatever
% algorithm nominally produced the permutation. The measurement is of the
% harness, not of the interleaver.
%
% A referee asking "what supports the O(N) claim?" needs construction timing:
% no channel, no cache, live build, repeated, summarised by median.
%
% WHAT THIS MEASURES
%   * live construction only - table_precomputed is passed empty, so every
%     method builds its permutation from scratch on every repetition
%   * one identical call path for all methods (interleaver_generic_pc), so
%     dispatch overhead is common-mode and cancels in comparisons
%   * median of `reps` repetitions after a discarded warm-up, because
%     construction times are right-skewed by allocation and JIT and the mean
%     is not the statistic you want
%   * per-length medians retained, so the scaling can be fitted rather than
%     asserted
%
% WHAT IT DOES NOT MEASURE
%   Deployment latency in a system that ships a permutation table: there the
%   relevant number is the table lookup, which is O(1) and equal for all
%   methods. Say which of the two a quoted figure is. They answer different
%   questions and only one of them is about the algorithm.
%
% CAVEATS THAT BELONG NEXT TO ANY QUOTED FIGURE
%   * MATLAB timing is not a proxy for a hardware implementation. It ranks
%     methods and reveals scaling; it does not predict FPGA/ASIC cost.
%   * methods that draw randomness per call (random, freqRandom) are timed
%     including that draw, which is inherent to them rather than overhead.
%   * a method refusing a length is reported as NaN, not as zero, and not
%     silently dropped: a method defined at fewer lengths is a finding.
%
% OUTPUT
%   T  table with one row per (method, N): median, min, iqr in microseconds,
%      plus a fitted log-log slope per method printed at the end.
%
% R.T. Sirmen harness, 2026-08

   if nargin < 3, opts = struct(); end
   if nargin < 1 || isempty(methods)
      methods = {'S', 'drp', 'goldenRP', 'multiDim', 'srandom', 'block'};
   end
   if nargin < 2 || isempty(lengths)
      try
         c = configure_simulation();
         lengths = getSizeList(c);
      catch
         lengths = 60:60:3000;
      end
      % Subsample: 12 well-spread lengths resolve a slope as well as 50 and
      % keep the benchmark under a minute.
      if numel(lengths) > 12
         idx = round(linspace(1, numel(lengths), 12));
         lengths = lengths(unique(idx));
      end
   end

   reps      = local_opt(opts, 'reps', 21);
   padSymbol = local_opt(opts, 'padSymbol', 0);
   maxExt    = local_opt(opts, 'maxExt', 0.0);
   dataDir   = local_opt(opts, 'dataDir', '');
   P         = local_opt(opts, 'paramsInt', struct());

   % Prime/factor tables are inputs to several constructions and must be
   % present, or those methods are timed on their failure path. The PERMUTATION
   % table is deliberately NOT loaded - that is the whole point.
   tp = []; tf = struct();
   if ~isempty(dataDir)
      [tp, tf, erT] = PrimeFactorLoader(dataDir);
      if erT ~= "", error('benchmark_runtime: PrimeFactorLoader failed: %s', erT); end
   else
      fprintf(2, ['  WARNING: no dataDir given, so prime/factor tables are empty.\n' ...
                  '  Methods that need them (S, prime, snake, algebraic) will\n' ...
                  '  either build them live - inflating their time - or refuse. Pass\n' ...
                  '  opts.dataDir for a comparison that means anything.\n']);
   end

   fprintf('\n=================================================================\n');
   fprintf('  RUNTIME BENCHMARK : live construction, no permutation table\n');
   fprintf('  %d methods x %d lengths x %d reps (+1 discarded warm-up)\n', ...
           numel(methods), numel(lengths), reps);
   fprintf('=================================================================\n');

   %% ---- measurement floor -------------------------------------------------
   % The timed region cannot cost less than: validate the input shape, and
   % apply a permutation. Anything at or near that cost is not being measured -
   % its construction is hidden under the floor, and a slope fitted through it
   % describes the harness, not the algorithm.
   %
   % This is not a refinement. In the first run of this benchmark S went from
   % 51.6 to 61.0 microseconds across a 50x range of N and reported slope 0.04;
   % srandom likewise. Those numbers say the construction is too cheap to time
   % here, and reporting 0.04 as an exponent would be a claim about noise.
   floorUs = zeros(1, numel(lengths));
   for li = 1:numel(lengths)
      N = lengths(li);
      x = 1:N; pp = randperm(N);
      tf_ = nan(1, reps);
      controlCorrectShape_1N(x);                       % warm-up
      for r = 1:reps
         tid = tic;
         [~, xx] = controlCorrectShape_1N(x);
         yy = xx(pp); %#ok<NASGU>
         tf_(r) = toc(tid);
      end
      floorUs(li) = median(tf_) * 1e6;
   end
   fprintf('  measurement floor: %.1f us at N=%d, %.1f us at N=%d\n', ...
           floorUs(1), lengths(1), floorUs(end), lengths(end));

   % TIME BUDGET. Some constructions are not merely slow at large N, they are
   % rejection-based and effectively do not terminate. s-random places each
   % symbol at least S = floor(sqrt(N/2)) - 1 away from the previous S, and the
   % rejection rate climbs with N until the search stalls; at N = 1e5 it does
   % not return. That is a property of the method and worth reporting, but the
   % benchmark must not hang on it.
   %
   % MATLAB cannot interrupt a call already running, so the guard has to be
   % predictive: lengths are visited in ascending order and, after each one,
   % the next call is skipped if the current cost - extrapolated by the square
   % of the length ratio, the worst case among the methods here - would exceed
   % the budget. A method stopped this way is recorded as 'over budget' for the
   % remaining lengths, not as a failure and not as missing data.
   budgetSec = local_opt(opts, 'budgetSec', 2.0);
   lengths   = sort(lengths(:).');
   fprintf('  per-call budget: %.1f s (methods exceeding it stop early)\n', budgetSec);

   rows = {};
   for mi = 1:numel(methods)
      m = methods{mi};
      fprintf('  %-14s ', m);
      stopped = false;
      lastSec = 0; lastN = 0; prevSec = 0; prevN = 0;

      for li = 1:numel(lengths)
         N  = lengths(li);
         fl = floorUs(lengths == N);

         % Predictive skip, BEFORE any call at this length.
         if stopped
            rows(end+1, :) = {m, N, NaN, NaN, NaN, fl(1), NaN}; %#ok<AGROW>
            fprintf('>');
            continue;
         end
         % Extrapolate with the exponent the method has actually been showing,
         % not with a fixed guess. A fixed N^2 was not conservative enough:
         % s-random's rejection search grows far faster than quadratic near its
         % feasibility limit, so a step that looked like 0.3 s took minutes. The
         % local exponent from the last two lengths tracks that; the floor of 2
         % keeps the guard from being fooled by a flat, constant-dominated pair.
         if lastN > 0
            expo = 2;
            if prevN > 0 && prevSec > 0 && lastSec > prevSec
               expo = max(2, log(lastSec / prevSec) / log(double(lastN) / double(prevN)));
            end
            predicted = lastSec * (double(N) / double(lastN))^expo;
            if predicted > budgetSec
               stopped = true;
               rows(end+1, :) = {m, N, NaN, NaN, NaN, fl(1), NaN}; %#ok<AGROW>
               fprintf('>');
               continue;
            end
         end

         x = 1:N;
         failed = false;

         % Warm-up, discarded: the first call pays for JIT and first-touch
         % allocation and is not representative of steady state. It also tells
         % us how many repetitions fit in the budget.
         t0 = NaN;
         try
            tid = tic;
            interleaver_generic_pc(x, m, padSymbol, maxExt, [], 2106, tp, tf, P);
            t0 = toc(tid);
         catch
            failed = true;
         end

         repsEff = reps;
         if ~failed && isfinite(t0) && t0 > 0
            repsEff = max(3, min(reps, floor(budgetSec / t0)));
         end

         t = nan(1, repsEff);
         if ~failed
            for r = 1:repsEff
               try
                  tid = tic;
                  [~, perm, ~, ~, ~, ~, erM] = ...
                     interleaver_generic_pc(x, m, padSymbol, maxExt, [], 2106, tp, tf, P);
                  el = toc(tid);
                  if erM ~= "" || isempty(perm)
                     failed = true; break;
                  end
                  t(r) = el;
               catch
                  failed = true; break;
               end
            end
         end

         if failed || all(isnan(t))
            rows(end+1, :) = {m, N, NaN, NaN, NaN, fl(1), NaN}; %#ok<AGROW>
            fprintf('.');
         else
            tv = t(~isnan(t));
            us = tv * 1e6;
            rows(end+1, :) = {m, N, median(us), min(us), iqr(us), fl(1), ...
                              median(us) / fl(1)}; %#ok<AGROW>
            prevSec = lastSec; prevN = lastN;
            lastSec = median(tv); lastN = N;
            if repsEff < reps, fprintf('~'); else, fprintf('+'); end
            if lastSec > budgetSec, stopped = true; end
         end
      end
      fprintf('\n');
   end
   fprintf('  legend: + measured   ~ measured with reduced reps   . refused   > over budget\n');

   T = cell2table(rows, 'VariableNames', ...
                  {'method', 'N', 'median_us', 'min_us', 'iqr_us', ...
                   'floor_us', 'overFloor'});

   %% ---- summary ---------------------------------------------------------
   fprintf('\n  %-14s %10s %10s %10s   %s   %s\n', ...
           'METHOD', 'median@min', 'median@max', 'slope', 'len ok', 'basis');
   fprintf('  %s\n', repmat('-', 1, 100));
   for mi = 1:numel(methods)
      m = methods{mi};
      sel = strcmp(T.method, m) & ~isnan(T.median_us);
      if ~any(sel)
         fprintf(2, '  %-14s %10s %10s %10s   0 / %d   no length completed\n', ...
                 m, '-', '-', '-', numel(lengths));
         continue;
      end
      Ns = T.N(sel); ts = T.median_us(sel); ov = T.overFloor(sel);

      % IS AN EXPONENT MEASURABLE AT ALL?
      % The gate is dynamic range, not distance from the shape-check floor.
      % That earlier gate never fired and was the wrong diagnostic: `block`
      % (10.8 us) is faster than S (50.1 us) through the same dispatcher, so
      % dispatch overhead is under 11 us and S's 50 us is its own constant, not
      % the harness's.
      %
      % What actually decides measurability is whether time moves with N. Over
      % an R-fold range of N a genuinely linear construction must show roughly
      % an R-fold rise in time. If it does not, the per-call constant dominates
      % and the fitted exponent describes that constant, not the algorithm.
      %
      % A sub-1.0 slope over a 50x range of N is NEVER evidence of sub-linear
      % scaling. It is evidence that the O(N) term is below the method's own
      % fixed cost in this range. Reporting 0.04 as an exponent would claim the
      % opposite of what the data says.
      rangeN = double(max(Ns)) / double(min(Ns));
      rangeT = max(ts) / min(ts);
      resolved = rangeT >= max(3, 0.15 * rangeN);

      if resolved && numel(Ns) >= 5
         pcoef = polyfit(log(double(Ns)), log(ts), 1);
         slopeStr = sprintf('%.2f', pcoef(1));
         fitNote  = sprintf('t x%.0f over N x%.0f - resolvable', rangeT, rangeN);
      else
         slopeStr = 'CONST';
         fitNote  = sprintf('t x%.2f over N x%.0f - constant-dominated, no exponent', ...
                            rangeT, rangeN);
      end
      fprintf('  %-14s %10.1f %10.1f %10s   %d / %d   %s\n', ...
              m, ts(1), ts(end), slopeStr, numel(Ns), numel(lengths), fitNote);
   end
   fprintf('  %s\n', repmat('-', 1, 68));
   fprintf(['  Times are microseconds, median of %d live constructions.\n\n' ...
            '  slope = d(log t)/d(log N): 1.00 linear, 2.00 quadratic.\n\n' ...
            '  "CONST" means time barely moved across the N range, so the per-call\n' ...
            '  constant dominates and NO exponent can be read. This is the normal\n' ...
            '  outcome for a cheap O(N) construction over a few thousand symbols in\n' ...
            '  MATLAB. It is NOT evidence of sub-linear scaling, and the fitted\n' ...
            '  number is deliberately withheld so it cannot be quoted as one.\n' ...
            '  To resolve those exponents, re-run over a much wider range, e.g.\n' ...
            '     benchmark_runtime(cheapMethods, round(logspace(3,5,10)), opts)\n' ...
            '  Leave srandom out of that call: its rejection search does not\n' ...
            '  return at the top of that range.\n\n' ...
            '  DO NOT RANK METHODS BY THESE TIMES. Some constructions are one call\n' ...
            '  to a compiled built-in, others are interpreted loops; two\n' ...
            '  implementations of the same complexity can differ by 10-100x on that\n' ...
            '  basis alone. Wall-clock here supports a WITHIN-method claim - does a\n' ...
            '  method scale as its analysis says - and does not support a\n' ...
            '  BETWEEN-method speed comparison. Quote analytical complexity for the\n' ...
            '  latter.\n\n' ...
            '  Construction time is paid once per (N, n, t) and stored. Per-frame\n' ...
            '  cost in deployment is the table lookup plus the permutation apply,\n' ...
            '  which is the floor row above and is equal for all methods. State\n' ...
            '  which of the two any quoted figure is.\n\n' ...
            '  Fewer "len ok" means the method did not complete at every length -\n' ...
            '  either it refused one (a domain property) or it exceeded the time\n' ...
            '  budget (a cost property). Both are results. s-random in particular is\n' ...
            '  rejection-based: it places each symbol at least floor(sqrt(N/2))-1\n' ...
            '  from the previous ones, the rejection rate climbs with N, and the\n' ...
            '  search stalls well before 1e5. Report the largest N at which a method\n' ...
            '  completed rather than extrapolating past it.\n\n'], reps);
end

%% ------------------------------------------------------------------------
function v = local_opt(s, f, dflt)
   if isstruct(s) && isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = dflt; end
end

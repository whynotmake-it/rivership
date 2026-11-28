## 0.2.1

 - **FEAT**: Widen SDK constraint to Dart `>=3.5.0 <4.0.0` and Flutter `>=3.24.0` (#319).
 - **FIX**: Silence `invalid_use_of_visible_for_testing_member` lint in `pumpAndSettleFixedTickers` (#319).
 - **DOCS**: Refresh README and example code samples (#370, #424).

## 0.2.0

 - **FEAT**: synchronize equal and harmonic fixed ticker rates through a shared scheduler by default, with per-ticker and provider opt-out controls.

    Tickers with equal intervals request frames together, and intervals that are exact multiples (such as 30 fps and 15 fps) align on shared scheduler boundaries. Opt out per ticker or provider by overriding `shareTicks`.

## 0.1.0

 - **FEAT**: initial release of `FixedTicker`, fixed ticker provider mixins, `TickerRateScope`, and fixed ticker testing utilities.

(() => {
  let initialization;
  async function init() {
    if (!initialization) {
      initialization = (async () => {
        if (!window.CrazyGames || !window.CrazyGames.SDK) {
          throw new Error('CrazyGames SDK v3 is not available.');
        }
        await window.CrazyGames.SDK.init();
      })();
    }
    return initialization;
  }
  async function requestRewarded(onStarted, onFinished, onError) {
    await init();
    return new Promise((resolve) => {
      let settled = false;
      const finish = (earned) => {
        if (settled) return;
        settled = true;
        resolve(earned);
      };
      try {
        window.CrazyGames.SDK.ad.requestAd('rewarded', {
          adStarted: () => { try { onStarted(); } catch (_) {} },
          adFinished: () => { try { onFinished(); } catch (_) {} finish(true); },
          adError: (error) => {
            console.warn('[CrazyGames] Rewarded ad error:', error);
            try { onError(); } catch (_) {}
            finish(false);
          },
        });
      } catch (error) {
        console.warn('[CrazyGames] Rewarded ad request failed:', error);
        try { onError(); } catch (_) {}
        finish(false);
      }
    });
  }
  window.CrazyGamesBridge = {
    init,
    requestRewarded,
    gameplayStart() {
      if (window.CrazyGames && window.CrazyGames.SDK) window.CrazyGames.SDK.game.gameplayStart();
    },
    gameplayStop() {
      if (window.CrazyGames && window.CrazyGames.SDK) window.CrazyGames.SDK.game.gameplayStop();
    },
  };
})();

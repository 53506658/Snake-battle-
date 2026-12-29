(function () {
  'use strict';

  const GAME_ID = '863ba0a9862e4b2ba8d6c42fc3d8b5d7';
  const SCRIPT_ID = 'gamedistribution-jssdk';
  let sdkPromise = null;
  let rewardedCompleted = false;

  function dispatchAdEvent(name) {
    window.dispatchEvent(new CustomEvent('gamedistribution:' + name));
  }

  function loadSdk() {
    if (sdkPromise) return sdkPromise;

    sdkPromise = new Promise((resolve, reject) => {
      let settled = false;
      const timeout = window.setTimeout(() => {
        if (settled) return;
        settled = true;
        reject(new Error('GameDistribution SDK initialization timed out.'));
      }, 20000);

      window.GD_OPTIONS = {
        gameId: GAME_ID,
        onEvent: function (event) {
          if (!event || !event.name) return;
          switch (event.name) {
            case 'SDK_READY':
              if (!settled) {
                settled = true;
                window.clearTimeout(timeout);
                resolve(true);
              }
              break;
            case 'SDK_GAME_PAUSE':
              dispatchAdEvent('pause');
              break;
            case 'SDK_GAME_START':
              dispatchAdEvent('resume');
              break;
            case 'SDK_REWARDED_WATCH_COMPLETE':
              rewardedCompleted = true;
              dispatchAdEvent('reward-complete');
              break;
            case 'SDK_ERROR':
              console.warn('[GameDistribution] SDK error:', event);
              break;
          }
        }
      };

      let script = document.getElementById(SCRIPT_ID);
      if (!script) {
        script = document.createElement('script');
        script.id = SCRIPT_ID;
        script.async = true;
        script.src = 'https://html5.api.gamedistribution.com/main.min.js';
        script.onerror = function () {
          if (settled) return;
          settled = true;
          window.clearTimeout(timeout);
          reject(new Error('Could not load GameDistribution SDK.'));
        };
        document.head.appendChild(script);
      }
    });

    return sdkPromise;
  }

  window.initializeGameDistribution = function () {
    return loadSdk().then(function () {
      if (window.gdsdk && typeof window.gdsdk.preloadAd === 'function') {
        window.gdsdk.preloadAd('rewarded').catch(function () {});
      }
      return true;
    });
  };

  window.showGameDistributionAd = function (rewarded) {
    // Never await SDK loading here: showAd must be called synchronously from
    // the user's button/tap gesture to satisfy browser activation policies.
    if (!rewarded || !window.gdsdk || typeof window.gdsdk.showAd !== 'function') {
      return Promise.resolve(false);
    }
    rewardedCompleted = false;
    try {
      return window.gdsdk.showAd('rewarded').then(function () {
        // Promise completion alone is not a reward. Only the SDK completion
        // event authorizes the in-game reward.
        return rewardedCompleted;
      }).catch(function (error) {
        console.warn('[GameDistribution] Rewarded ad unavailable or failed:', error);
        return false;
      });
    } catch (error) {
      console.warn('[GameDistribution] Rewarded ad unavailable or failed:', error);
      return Promise.resolve(false);
    }
  };

  window.showGameDistributionInterstitial = function () {
    if (!window.gdsdk || typeof window.gdsdk.showAd !== 'function') {
      return Promise.resolve(false);
    }
    try {
      return window.gdsdk.showAd().then(function () {
        return true;
      }).catch(function (error) {
        console.warn('[GameDistribution] Interstitial unavailable or failed:', error);
        return false;
      });
    } catch (error) {
      console.warn('[GameDistribution] Interstitial unavailable or failed:', error);
      return Promise.resolve(false);
    }
  };
})();

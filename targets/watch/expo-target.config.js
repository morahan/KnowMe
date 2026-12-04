/** @type {import('@bacons/apple-targets/app.plugin').Config} */
module.exports = {
  type: 'watch',
  name: 'KnowMeWatch',
  displayName: 'KnowMe',
  bundleIdentifier: '.watchkitapp',
  deploymentTarget: '11.0',
  icon: '../../assets/icon.png',
  frameworks: ['SwiftUI', 'WatchConnectivity'],
};

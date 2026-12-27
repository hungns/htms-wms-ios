/* Chạy trước cau-noi.js: trên iPhone, iPad cho trang WMS cùng những gì bản Android có.
   1. window.HtmApp.postMessage, như cầu nối của Android (CauNoi.swift nhận).
   2. BarcodeDetector: Safari không có. Quét bằng bộ đọc mã của iPhone nên đọc được cả mã vạch, không chỉ QR.
   3. navigator.vibrate: iPhone không cho trang web rung, app rung giúp. */
(() => {
  'use strict';
  const noi = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.htm;
  if (!noi || window.top !== window || window.HtmApp) return;
  window.HtmApp = { ios: true, postMessage: s => noi.postMessage(s) };

  const LOAI = ['qr_code', 'code_128', 'code_39', 'code_93', 'ean_13', 'ean_8', 'itf', 'data_matrix', 'pdf417', 'aztec', 'upc_e'];
  if (!('BarcodeDetector' in window)) window.BarcodeDetector = class {
    constructor(o) { this.loai = ((o && o.formats) || LOAI).filter(x => LOAI.includes(x)); this.cv = document.createElement('canvas'); }
    static async getSupportedFormats() { return LOAI.slice(); }
    async detect(v) {
      const rong = v.videoWidth || v.naturalWidth || v.width, cao = v.videoHeight || v.naturalHeight || v.height;
      if (!rong || !cao) return [];
      const k = Math.min(1, 1280 / Math.max(rong, cao)), cv = this.cv; cv.width = Math.round(rong * k); cv.height = Math.round(cao * k);
      cv.getContext('2d').drawImage(v, 0, 0, cv.width, cv.height);
      const ds = await window.HtmDocMa(cv.toDataURL('image/jpeg', 0.8).split(',')[1], this.loai);
      return ds.map(x => ({ rawValue: x.ma, format: x.loai, boundingBox: new DOMRect(x.x * rong, x.y * cao, x.w * rong, x.h * cao) }));
    }
  };
  Object.defineProperty(navigator, 'vibrate', { configurable: true, value: mau => { noi.postMessage(JSON.stringify({ viec: 'rung', mau: [].concat(mau) })); return true; } });
})();

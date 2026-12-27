/* Sáng, tối trong app. Người dùng chọn Sáng, Tối, Theo máy ở menu tài khoản, dòng Hiển thị, như trên web.
   App chưa chọn gì thì đi theo máy (web mặc định Sáng vì máy tính ở kho dùng chung). Báo màu nền cho phần Android để lúc mở lại, tải lại không nháy trắng. */
(() => {
  'use strict';
  const app = window.HtmApp; if (!app || window.top !== window || window.HtmCheDo) return; window.HtmCheDo = true;
  try { if (!localStorage.getItem('htmCheDo')) { localStorage.setItem('htmCheDo', '1'); if (!localStorage.getItem('wmsGiaoDien')) localStorage.setItem('wmsGiaoDien', 'may'); } } catch { /* máy không cho lưu: theo mặc định của trang */ }
  let cu = null;
  const bao = () => { const toi = document.documentElement.dataset.theme === 'toi'; if (toi !== cu) { cu = toi; app.postMessage(JSON.stringify({ viec: 'mau', toi })); } };
  const dung = () => { new MutationObserver(bao).observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] }); bao(); };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', dung); else dung();
})();

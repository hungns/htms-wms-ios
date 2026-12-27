/* Phần chỉ app có, chạy cùng cau-noi.js:
   1. Máy chủ còn bản WMS cũ thì đưa màn kiểu app vào (HtmManMoi trong man-moi.js: khung quét, nút Quét chung, khung màn điện thoại). Máy chủ có rồi thì dùng bản của máy chủ.
   2. Kéo trang xuống từ đầu trang để tải lại (app không có thanh địa chỉ và nút tải lại như trình duyệt). */
(() => {
  'use strict';
  if (window.top !== window || window.HtmChamQuet || !matchMedia('(pointer: coarse)').matches) return;
  window.HtmChamQuet = true;

  /* Các màn chỉ tải sau khi đăng nhập: chờ app.js chạy xong (có hàm ve) rồi mới đưa vào */
  const seCo = n => !!document.querySelector(`script[src*="${n}"]`);   // trang chưa gộp gói: máy chủ có tệp này, chỉ là chưa tải tới
  function manMoi() {
    const m = window.HtmManMoi; if (!m || typeof window.ve !== 'function' || !window.QuetCam) return false;
    // QuetCam của trang là hằng, các màn gọi thẳng tên đó nên phải thay ruột chứ không thay biến
    if (!(window.QuetCam.ban >= 5)) { const cu = window.QuetCam; m['quet-camera'](); Object.assign(cu, window.QuetCam); window.QuetCam = cu; }
    if (!window.QuetChung && !seCo('quet-chung.js')) {
      m['quet-chung']();
      const k = document.createElement('style'); k.textContent = '.xn-viec { grid-template-columns: repeat(2, minmax(0, 1fr)) !important; } .xn-viec .nut { min-width: 0; padding-inline: 8px; white-space: normal; line-height: 1.25; }'; document.head.append(k);
    }
    if (!window.KhungDt && !seCo('khung-dien-thoai.js')) m['khung-dien-thoai']();
    return true;
  }
  let tay = null;
  function dung() {
    const k = document.createElement('style');
    k.textContent = `
      a, button, label, summary, [data-act] { touch-action: manipulation; }
      button, summary, .nut { -webkit-user-select: none; user-select: none; }
      .htm-keo { position: fixed; top: 0; left: 50%; z-index: 40; padding: 10px 16px; border-radius: 0 0 8px 8px; background: #1F3366; color: #fff; font-size: 14px; transform: translate(-50%, -110%); pointer-events: none; }`;
    document.head.append(k);
    tay = document.createElement('div'); tay.className = 'htm-keo'; tay.setAttribute('role', 'status'); document.body.append(tay);
    if (!manMoi() && window.HtmManMoi) { const o = new MutationObserver(() => { if (manMoi()) o.disconnect(); }); o.observe(document.documentElement, { childList: true, subtree: true }); }
  }

  /* Kéo xuống để tải lại. Không nhận khi đang mở hộp, đang gõ dở một ô, hay ngón tay đặt trong vùng tự cuộn chưa ở đầu. */
  const K = { y: 0, x: 0, dang: false, du: false }, NGUONG = 110;
  let daSua = false;   // đã nhập gì đó ở màn này mà chưa rời màn: không tải lại, kẻo mất
  addEventListener('input', e => { if (e.isTrusted && e.target.closest && e.target.closest('#view')) daSua = true; }, true);
  addEventListener('change', e => { if (e.isTrusted && e.target.closest && e.target.closest('#view')) daSua = true; }, true);
  addEventListener('hashchange', () => { daSua = false; });
  const dangGo = () => { if (daSua) return true; const a = document.activeElement; return !!(a && a.matches('input:not([type=checkbox]):not([type=radio]), textarea') && a.value); };
  const cuonDo = t => { for (let e = t; e && e !== document.body; e = e.parentElement) if (e.scrollTop > 0 || (e.nodeName === 'CANVAS') || e.nodeName === 'svg') return true; return false; };
  document.addEventListener('touchstart', e => {
    K.dang = e.touches.length === 1 && scrollY <= 0 && !document.querySelector('dialog[open], .kdt-loc.mo') && !dangGo() && !cuonDo(e.target); K.du = false;
    K.y = e.touches[0].clientY; K.x = e.touches[0].clientX;
  }, { passive: true });
  document.addEventListener('touchmove', e => {
    if (!K.dang) return;
    const dy = e.touches[0].clientY - K.y, dx = Math.abs(e.touches[0].clientX - K.x);
    if (e.touches.length > 1 || dy < -8 || dx > Math.max(24, dy) || scrollY > 0) { K.dang = false; tay.style.transform = ''; return; }
    if (dy < 20) return;
    K.du = dy > NGUONG; tay.textContent = K.du ? 'Thả tay để tải lại' : 'Kéo xuống để tải lại';
    tay.style.transform = `translate(-50%, ${Math.min(0, dy - NGUONG)}px)`;
  }, { passive: true });
  const tha = () => {
    if (!K.dang) return; K.dang = false;
    if (K.du) { tay.textContent = 'Đang tải lại...'; location.reload(); } else if (tay) tay.style.transform = '';
  };
  document.addEventListener('touchend', tha); document.addEventListener('touchcancel', () => { K.dang = false; if (tay) tay.style.transform = ''; });

  if (document.body) dung(); else document.addEventListener('DOMContentLoaded', dung);
})();

/* Đăng nhập bằng vân tay, khuôn mặt. Phần Android ở SinhTrac.java; trang WMS không phải sửa gì, máy chủ bản nào cũng dùng được.
   Lần đầu: gõ mật khẩu, để dấu "Lần sau vào bằng vân tay", máy chủ nhận đúng thì Android hỏi vân tay một lần rồi lưu.
   Lần sau: màn đăng nhập có nút vào bằng vân tay; app vừa mở mà gặp màn này thì hỏi luôn. Mật khẩu đã đổi thì bỏ bản lưu, mời gõ lại.
   Đang đăng nhập sẵn thì bật, tắt ở menu tài khoản, Cài đặt (khung-dien-thoai.js gọi hoi, bat, tat); lần mở đầu tiên app mời một lần. */
(() => {
  'use strict';
  const app = window.HtmApp; if (!app || window.top !== window || window.HtmSinhTrac) return;
  const gui = o => app.postMessage(JSON.stringify(o));
  const KHOA = 'wmsKhongVanTay', nho = v => { try { if (v === undefined) return localStorage.getItem(KHOA) === '1'; if (v) localStorage.setItem(KHOA, '1'); else localStorage.removeItem(KHOA); } catch { /* không lưu được thì lần sau hỏi lại */ } return false; };
  let tt = null, tuVao = false, choBat = null; const choHoi = [];
  const form = () => document.querySelector('form[data-act="dang-nhap"]');
  function gan() {
    const f = form(); if (!f || !tt || !tt.co || f.querySelector('.htm-st')) return;
    const h = document.createElement('div'); h.className = 'htm-st mt-3';
    if (tt.dn) {
      h.innerHTML = '<button type="button" class="nut chinh" style="width:100%;min-height:52px"></button><p class="nho mt-3" style="display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:12px"><span>Hoặc gõ mật khẩu</span><button type="button" class="nut nhe" style="min-height:44px">Bỏ vân tay</button></p>';
      const [vao, bo] = h.querySelectorAll('button');
      vao.textContent = `Vào bằng vân tay, khuôn mặt (${tt.dn})`;
      vao.addEventListener('click', () => gui({ viec: 'st-mo' }));
      bo.addEventListener('click', () => { gui({ viec: 'st-xoa' }); h.remove(); tt.dn = ''; gan(); });
      f.querySelector('label').before(h);
    } else {
      h.innerHTML = '<label style="display:flex;align-items:center;gap:10px;min-height:48px"><input type="checkbox" style="width:24px;height:24px"> Lần sau vào bằng vân tay, khuôn mặt</label>';
      const o = h.querySelector('input'); o.checked = !nho(); o.addEventListener('change', () => nho(!o.checked));
      f.querySelector('.hang-nut').before(h);
    }
  }
  // Giữ tên và mật khẩu vừa gửi trong bộ nhớ của app, chờ trang vào được mới lưu
  addEventListener('submit', e => {
    const f = e.target; if (!e.isTrusted || !f.matches('form[data-act="dang-nhap"]')) return;
    try { sessionStorage.setItem('htmVuaVao', '1'); } catch { /* không lưu được thì có thể mời thêm một lần */ }
    const o = f.querySelector('.htm-st input');   // máy đã giữ một tài khoản thì không có ô này: người mượn máy gõ mật khẩu không đè lên
    gui(o && o.checked ? { viec: 'st-giu', dn: f.dn.value.trim().toLowerCase(), mk: f.mk.value } : { viec: 'st-bo' });
  }, true);
  /* Đã vào được: có phiên và các màn đã chạy. Trang có thể tải lại sau khi đăng nhập nên hỏi app chứ không nhớ ở trang */
  function choVao() {
    const p = typeof PHIEN_DB !== 'undefined' && PHIEN_DB; if (!p || !p.dn || typeof window.ve !== 'function' || form() || document.querySelector('form[data-act="dang-nhap-2"]')) return false;
    gui({ viec: 'st-vao', dn: p.dn }); setTimeout(moi, 2500, p); return true;
  }
  /* Người đã đăng nhập từ trước không gặp màn đăng nhập nên không biết có vân tay: mời một lần trên mỗi máy */
  function moi(p) {
    try { if (p.demo || nho() || localStorage.getItem('htmMoiVanTay') || sessionStorage.getItem('htmVuaVao')) return; } catch { return; }
    if (!window.KhungDt || !KhungDt.caiDat || document.querySelector('dialog[open]')) return;
    HtmSinhTrac.hoi().then(o => { if (!o.co || o.dn || document.querySelector('dialog[open]')) return; localStorage.setItem('htmMoiVanTay', '1'); KhungDt.caiDat(true); });
  }
  window.HtmSinhTrac = {
    tt(o) { tt = o; choHoi.splice(0).forEach(f => f(o)); gan(); if (o.dn && o.tu && form()) gui({ viec: 'st-mo' }); },
    vao(o) {
      const f = form(); if (!f || !o) return;
      f.dn.value = o.dn; f.mk.value = o.mk; tuVao = true; f.requestSubmit(f.querySelector('.hang-nut .nut.chinh'));
    },
    hoi: () => new Promise(r => { choHoi.push(r); gui({ viec: 'st-hoi' }); }),
    tat() { gui({ viec: 'st-xoa' }); tt = null; nho(true); },
    /* Hỏi máy chủ mật khẩu có đúng không bằng một lần đăng nhập không mang cookie, xong đăng xuất đúng phiên đó: phiên đang làm việc, các máy khác không đổi */
    async bat(dn, mk) {
      const goi = (duong, than, ma) => fetch(API_DB + duong, { method: 'POST', credentials: 'omit', cache: 'no-store', headers: { 'Content-Type': 'application/json', ...(ma ? { Authorization: `Bearer ${ma}` } : {}) }, body: JSON.stringify(than) });
      let thietBi; try { thietBi = (JSON.parse(localStorage.getItem('wmsThietBi')) || {})[dn]; } catch { /* chưa có thẻ máy */ }
      const r = await goi('/api/dang-nhap', { dn, mk, thietBi }).catch(() => { throw new Error('Mất mạng, chưa kiểm được mật khẩu. Thử lại.'); }), d = await r.json().catch(() => ({}));
      if (!r.ok) throw new Error(d.ma === 'SAI_DANG_NHAP' ? 'Mật khẩu chưa đúng.' : d.loi || 'Máy chủ chưa trả lời. Thử lại.');
      if (d.token) goi('/api/dang-xuat', {}, d.token).catch(() => { /* phiên thử tự hết hạn */ });
      nho(false); tt = null; if (choBat) choBat(false);
      return new Promise(ok => { choBat = ok; gui({ viec: 'st-giu', dn, mk }); gui({ viec: 'st-vao', dn }); });
    },
    xong(duoc) { if (choBat) { const f = choBat; choBat = null; f(duoc); if (!duoc) return; } if (duoc && typeof bao === 'function') bao('Lần sau vào bằng vân tay, khuôn mặt.'); else if (!duoc) nho(true); },
  };
  let daVao = '';
  const xem = () => {
    if (form()) { daVao = ''; if (!tt) { tt = {}; gui({ viec: 'st-hoi' }); } else gan(); }
    else if (daVao !== 'xong' && choVao()) { daVao = 'xong'; tt = null; }
    // Bản lưu không còn đúng: chỉ khi máy chủ báo sai mật khẩu, không phải mất mạng
    const l = tuVao && document.querySelector('form[data-act="dang-nhap"] [data-loi]:not([hidden])');
    if (l) {
      tuVao = false;
      if (/^Sai tên/.test(l.textContent)) { gui({ viec: 'st-xoa' }); tt = { co: true, dn: '' }; const h = document.querySelector('.htm-st'); if (h) h.remove(); l.textContent = 'Mật khẩu đã đổi. Gõ mật khẩu mới để bật lại vân tay.'; gan(); }
    }
  };
  const dung = () => { new MutationObserver(xem).observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['hidden'] }); xem(); };
  if (document.body) dung(); else document.addEventListener('DOMContentLoaded', dung);
})();

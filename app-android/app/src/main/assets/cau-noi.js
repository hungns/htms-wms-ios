/* Chạy trước mã của trang WMS, chỉ trên đúng tên miền WMS (ManChinh.java đặt luật nguồn).
   WebView không tự làm được các việc mà trình duyệt có sẵn: tải file blob:, window.print(), in ở cửa sổ con, chia sẻ sang ứng dụng khác,
   đọc bộ nhớ tạm. Tệp này chuyển các việc đó sang phần Android
   qua HtmApp.postMessage. Trang WMS không phải sửa gì. */
(() => {
  'use strict';
  const app = window.HtmApp;
  if (!app || window.top !== window || window.HtmTai) return;
  const gui = o => app.postMessage(JSON.stringify(o));
  const KHO = new Map(), PHAN = 384 * 1024;   // chia hết cho 3 để ghép base64 từng phần không bị đệm giữa chừng
  const tao = URL.createObjectURL.bind(URL), bo = URL.revokeObjectURL.bind(URL);
  URL.createObjectURL = o => { const u = tao(o); if (o instanceof Blob) KHO.set(u, o); return u; };
  URL.revokeObjectURL = u => { bo(u); setTimeout(() => KHO.delete(u), 60e3); };

  const b64 = b => new Promise((ok, hong) => {
    const r = new FileReader(); r.onload = () => ok(String(r.result).split(',')[1] || ''); r.onerror = () => hong(r.error); r.readAsDataURL(b);
  });
  let so = 0;
  async function luu(blob, ten) {
    const id = ++so;
    gui({ viec: 'tep-mo', id, ten: ten || '', kieu: blob.type || '' });
    try {
      for (let i = 0; i < blob.size; i += PHAN) gui({ viec: 'tep-phan', id, noiDung: await b64(blob.slice(i, i + PHAN)) });
      gui({ viec: 'tep-xong', id });
    } catch { gui({ viec: 'tep-hong', id }); }
  }
  /* url: blob: của trang, hoặc đường dẫn cùng tên miền. ten: tên file gợi ý */
  window.HtmTai = async (url, ten) => {
    const b = KHO.get(url); if (b) return luu(b, ten);
    try {
      const r = await fetch(url); if (!r.ok) throw new Error(r.status);
      return luu(await r.blob(), ten || decodeURIComponent(new URL(url, location.href).pathname.split('/').pop()));
    } catch { gui({ viec: 'tep-hong', id: ++so, ten: ten || '' }); }
  };
  const laTai = a => a && a.hasAttribute('download') && (KHO.has(a.href) || a.origin === location.origin);
  const bam = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () { return laTai(this) && KHO.has(this.href) ? window.HtmTai(this.href, this.download) : bam.call(this); };
  // Nghe ở lượt cuối: màn nào đã tự xử lý lượt bấm (preventDefault) thì thôi
  addEventListener('click', e => {
    const a = !e.defaultPrevented && e.target.closest && e.target.closest('a[download]'); if (!laTai(a)) return;
    e.preventDefault(); window.HtmTai(a.href, a.download);
  });

  window.print = () => { dispatchEvent(new Event('beforeprint')); gui({ viec: 'in' }); };
  const moCu = window.open;
  window.open = function (...a) {
    const w = moCu.apply(window, a);
    try { if (w && !a[0]) w.print = () => gui({ viec: 'in-con' }); } catch { /* cửa sổ khác nguồn */ }
    return w;
  };

  /* Chia sẻ và đọc bộ nhớ tạm: Android làm xong gọi HtmXong(id, chữ), hỏng thì chữ là null. Trang WMS dùng navigator.share, clipboard.readText như trên trình duyệt. */
  const CHO = new Map();
  const hoi = (viec, them) => new Promise((ok, hong) => { const id = ++so; CHO.set(id, [ok, hong]); gui({ viec, id, ...them }); });
  window.HtmXong = (id, chu) => { const c = CHO.get(id); CHO.delete(id); if (c) { if (chu === null) c[1](new DOMException('Không làm được', 'NotAllowedError')); else c[0](chu); } };
  const TEP_TOI_DA = 20 * 1024 * 1024, vua = ds => ds.reduce((t, f) => t + f.size, 0) <= TEP_TOI_DA;
  const them = (o, ten, ham) => Object.defineProperty(o, ten, { value: ham, configurable: true });
  them(navigator, 'canShare', d => !!d && !!(d.text || d.url || d.title || (d.files && d.files.length)) && vua([...(d.files || [])]));
  them(navigator, 'share', async d => {
    if (!navigator.canShare(d)) throw new TypeError('Không có gì để chia sẻ, hoặc file quá 20 MB');
    const tep = []; for (const f of d.files || []) tep.push({ ten: f.name, kieu: f.type, noiDung: await b64(f) });
    await hoi('chia', { chu: [d.text, d.url].filter(Boolean).join('\n'), tieuDe: d.title || '', tep });
  });
  // Chỉ đọc khi người dùng vừa bấm nút, không đọc ngầm
  if (navigator.clipboard) them(navigator.clipboard, 'readText', async () => {
    if (navigator.userActivation && !navigator.userActivation.isActive) throw new DOMException('Cần bấm nút', 'NotAllowedError');
    return hoi('dan');
  });

  const han = (viec, ms) => Promise.race([viec, new Promise((_, hong) => setTimeout(() => hong(new Error('lâu')), ms))]);
  /* Đọc chữ trên ảnh ngay trong máy (DocChu.java). Vào: ảnh JPEG dạng base64; ra: [{ chu, tin }]. Hỏng hoặc quá 8 giây thì báo lỗi để trang nhờ máy chủ */
  window.HtmDocChu = async noiDung => JSON.parse(await han(hoi('doc-chu', { noiDung }), 8000));

  /* Đọc mã vạch, QR trên ảnh bằng bộ đọc của iPhone (DocAnh.swift), cho BarcodeDetector ở noi-ios.js. Android có sẵn BarcodeDetector */
  if (app.ios) window.HtmDocMa = async (noiDung, loai) => JSON.parse(await han(hoi('doc-ma', { noiDung, loai }), 4000));

  /* Dữ liệu tạm trên máy (DonDep.java): đo và xóa bớt, trả số byte còn lại. Đăng nhập, cài đặt giữ nguyên */
  window.HtmDon = { co: async () => Number(await hoi('don-do')), xoa: async () => Number(await han(hoi('don-xoa'), 15000)) };

  /* Màn quyền của app trong cài đặt máy: người dùng bật, tắt camera ở đó */
  window.HtmQuyen = { mo: () => gui({ viec: 'mo-quyen' }) };

  /* Tin của kho ra màn hình khóa (BaoTin.java): trả { co, bat, quyen, ma, nen, ban }. Trang lo phần đăng ký máy với máy chủ (nhan-tin-may.js) */
  const tin = viec => async () => JSON.parse(await hoi(viec));
  if (!app.ios) window.HtmDay = { hoi: tin('tin-hoi'), bat: tin('tin-bat'), tat: tin('tin-tat') };

  /* File chia sẻ từ Zalo, Gmail, Files sang app: Android giữ file, trang đọc qua /__app/nhan/<số> khi đã đăng nhập và các màn đã tải, rồi XepTep hỏi đưa vào đâu */
  let choNhan = 0;
  window.HtmNhan = ds => {
    clearInterval(choNhan); let lan = 0;
    choNhan = setInterval(async () => {
      if (typeof PHIEN_DB === 'undefined' || !PHIEN_DB || typeof window.ve !== 'function' || document.readyState !== 'complete' || document.querySelector('#hop[open]')) return;
      if (!window.XepTep || !XepTep.nhanKhay) { if (++lan > 10) { clearInterval(choNhan); gui({ viec: 'nhan-chua-co' }); } return; }
      clearInterval(choNhan);
      try {
        const tep = []; for (const t of ds) tep.push(new File([await (await fetch('/__app/nhan/' + t.id)).blob()], t.ten, { type: t.kieu }));
        XepTep.nhanKhay(tep);
      } catch { bao('Chưa đọc được file vừa chia sẻ. Chia sẻ lại từ ứng dụng kia.', true); }
      gui({ viec: 'nhan-xong' });
    }, 400);
  };

  /* Nút Quay lại, vuốt mép màn của máy. Trả true khi đã xử lý (đóng hộp, về màn mở đầu), 'thoat' khi đang ở màn mở đầu, false thì phần Android lùi một màn.
     KhungO và khung hỏi AI tự ghi vào lịch sử trang nên cứ để lùi. */
  window.HtmLui = () => {
    const ds = document.querySelectorAll('dialog[open]'), d = ds[ds.length - 1];
    if (!d && history.state && (history.state.kco || history.state.tla)) return false;
    if (!d) return window.KhungDt ? window.KhungDt.lui() : false;
    if (d.dispatchEvent(new Event('cancel', { cancelable: true }))) d.close();
    else if (d.querySelector('form[data-act^=dang-nhap], [data-act=chon-vai-demo], [data-act=vao-cho], form[data-act=doi-mk][data-bat-buoc]')) return 'thoat';   // màn đăng nhập không đóng được: ra khỏi app
    return true;
  };
})();

// BSI Remote — página de download: versão atual e disponibilidade dos arquivos.
(function () {
  'use strict';
  var year = document.getElementById('year');
  if (year) year.textContent = String(new Date().getFullYear());

  function fmtSize(bytes) {
    return (bytes / (1024 * 1024)).toFixed(1).replace('.', ',') + ' MB';
  }
  function fmtDate(iso) {
    var p = String(iso || '').split('-');
    return p.length === 3 ? p[2] + '/' + p[1] + '/' + p[0] : '—';
  }
  function setText(id, text) {
    var el = document.getElementById(id);
    if (el) el.textContent = text;
  }
  function markUnavailable() {
    var btn = document.getElementById('btn-download');
    if (btn) {
      btn.setAttribute('aria-disabled', 'true');
      btn.removeAttribute('href');
      btn.lastChild.textContent = ' Download disponível em breve';
    }
    var links = document.querySelectorAll('#downloads .dl, #link-setup');
    for (var i = 0; i < links.length; i++) links[i].classList.add('unavailable');
    setText('v-version', 'em preparação');
  }

  fetch('/download/version.json', { cache: 'no-cache' })
    .then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
    .then(function (v) {
      var files = v.files || {};
      if (!files['BSI-Remote-Cliente.exe']) return markUnavailable();
      setText('v-version', v.version);
      setText('v-date', fmtDate(v.date));
      if (v.rustdesk) setText('v-base', 'RustDesk ' + v.rustdesk + ' (código aberto)');
      setText('version-label', 'Versão ' + v.version + ' · Windows 10 e 11 (64 bits) · ' +
        fmtSize(files['BSI-Remote-Cliente.exe'].size));
      var links = document.querySelectorAll('#downloads .dl');
      for (var i = 0; i < links.length; i++) {
        var name = links[i].querySelector('strong').textContent;
        if (!files[name]) links[i].classList.add('unavailable');
      }
      if (!files['BSI-Remote-Setup.exe']) {
        var s = document.getElementById('link-setup');
        if (s) s.classList.add('unavailable');
      }
    })
    .catch(markUnavailable);
})();

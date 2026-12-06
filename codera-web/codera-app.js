(() => {
    const $ = (id) => document.getElementById(id);
    const wrap = $('wrap');
    const lcd = $('lcd');
    const freq = $('freq');
    const flag = $('flag');
    const knob = $('knob');
    const knobLabel = $('knobLabel');
    const volBar = $('volBar');
    const volPct = $('volPct');
    const brand = $('brand');
    const legend = $('legend');
    const mute = $('mute');
    const ok = $('ok');
    const measure = $('measure');

    let state = { powered: false, frequency: 1, volume: 60, loud: false, keys: {}, legend: [] };
    let flagTimer = null;
    let hideTimer = null;
    let shown = false;
    let lastWheel = 0;

    const soundCache = {};
    function playSound(file, volume) {
        if (!file) return;
        if (!soundCache[file]) {
            soundCache[file] = new Audio(`${file}`);
            soundCache[file].preload = 'auto';
        }
        const audio = soundCache[file].cloneNode();
        audio.volume = Math.max(0, Math.min(1, Number(volume) || 0));
        audio.play().catch(() => null);
    }
    ['codera-click-on.ogg', 'codera-click-off.ogg', 'codera-power.ogg'].forEach((file) => {
        soundCache[file] = new Audio(`${file}`);
        soundCache[file].preload = 'auto';
    });

    function slideIn() {
        clearTimeout(hideTimer);
        shown = true;
        wrap.classList.remove('hidden');
        void wrap.offsetWidth;
        wrap.classList.add('is-in');
    }

    function slideOut() {
        shown = false;
        wrap.classList.remove('is-in');
        clearTimeout(hideTimer);
        hideTimer = setTimeout(() => wrap.classList.add('hidden'), 260);
    }

    const resource = () => (typeof window.GetParentResourceName === 'function' ? window.GetParentResourceName() : 'radio');
    const post = (name, body) => fetch(`https://${resource()}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(body || {}),
    }).catch(() => null);

    const esc = (v) => String(v === undefined || v === null ? '' : v).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

    const formatFreq = (value) => {
        const n = Number(value);
        if (!isFinite(n)) return '';
        return (Math.round(n * 10) / 10).toFixed(1);
    };

    function showFlag(text, error, ms) {
        clearTimeout(flagTimer);
        flag.textContent = text || '';
        flag.classList.toggle('is-error', !!error);
        flagTimer = null;
        if (ms) flagTimer = setTimeout(() => { flagTimer = null; flag.textContent = ''; flag.classList.remove('is-error'); renderFlag(); }, ms);
    }

    function renderFlag() {
        if (flag.textContent) return;
        if (state.powered && state.loud) flag.textContent = 'LOUD';
    }

    function fitFreq() {
        measure.textContent = freq.value || '0';
        freq.style.width = `${Math.ceil(measure.getBoundingClientRect().width) + 4}px`;
    }

    let typing = false;
    function setTyping(on) {
        if (typing === on) return;
        typing = on;
        lcd.classList.toggle('is-typing', on);
        post('typing', { typing: on });
    }

    const isLoudKey = (item) => String(item.key).toUpperCase() === String((state.keys || {}).loudspeaker || 'L').toUpperCase();

    function renderLegend() {
        const items = (state.legend || []).filter((item) => !(isLoudKey(item) && state.loudEnabled === false));
        const rows = [];
        for (let i = 0; i < items.length; i += 2) rows.push(items.slice(i, i + 2));
        legend.innerHTML = rows.map((row) => `<div class="legend__row">${row.map((item, i) => {
            const keys = `<span class="keycap">${esc(item.key)}</span>${item.second ? `<span class="hint__or">/</span><span class="keycap">${esc(item.second)}</span>` : ''}`;
            return `${i ? '<span class="sep">/</span>' : ''}<span class="hint${isLoudKey(item) ? ' is-loud' : ''}">${keys}<span>${esc(item.label)}</span></span>`;
        }).join('')}</div>`).join('');
    }

    function render(keepInput) {
        lcd.classList.toggle('is-off', !state.powered);
        knob.classList.toggle('is-off', !state.powered);
        knobLabel.textContent = state.powered ? 'ON' : 'OFF';
        ok.classList.toggle('is-on', !!state.powered);
        if (!keepInput) freq.value = formatFreq(state.frequency);
        fitFreq();
        volBar.style.width = `${Math.max(0, Math.min(100, state.volume))}%`;
        volPct.textContent = `${Math.round(state.volume)}%`;
        mute.classList.toggle('is-active', state.volume <= 0);
        legend.querySelectorAll('.is-loud').forEach((el) => el.classList.toggle('is-dim', !(state.powered && state.loud)));
        brand.textContent = state.brand || '';
        if (!flagTimer) { flag.textContent = ''; renderFlag(); }
    }

    function tune() {
        const value = Number(freq.value);
        if (!freq.value || !isFinite(value) || value < (state.min || 0) || value > (state.max || 9999)) {
            lcd.classList.remove('is-error');
            void lcd.offsetWidth;
            lcd.classList.add('is-error');
            showFlag('INVALID', true, 1600);
            post('key');
            return;
        }
        post('tune', { frequency: value });
        freq.blur();
    }

    freq.addEventListener('input', fitFreq);
    if (document.fonts) document.fonts.ready.then(fitFreq);
    freq.addEventListener('focus', () => setTyping(true));
    freq.addEventListener('blur', () => setTyping(false));

    freq.addEventListener('beforeinput', (e) => {
        if (!e.data) return;
        if (!/^[0-9.]+$/.test(e.data)) { e.preventDefault(); return; }
        if (e.data.includes('.') && freq.value.includes('.')) { e.preventDefault(); return; }
        const next = freq.value.slice(0, freq.selectionStart) + e.data + freq.value.slice(freq.selectionEnd);
        const parts = next.split('.');
        if (parts[1] && parts[1].length > 1) { e.preventDefault(); return; }
        if (parts[0].length > 3) { e.preventDefault(); return; }
        post('key');
    });

    document.addEventListener('keydown', (e) => {
        if (!shown) return;
        const k = state.keys || {};
        if (e.key === 'Escape') {
            e.preventDefault();
            if (typing) { freq.value = formatFreq(state.frequency); freq.blur(); return; }
            post('close');
            return;
        }
        if (e.key === 'Enter') { e.preventDefault(); if (typing) tune(); else freq.focus(); return; }
        if (typing) { if (e.key === 'Backspace') post('key'); return; }
        if (e.key.toLowerCase() === String(k.power || 'E').toLowerCase()) { e.preventDefault(); post('power'); return; }
        if (e.key.toLowerCase() === String(k.loudspeaker || 'L').toLowerCase()) { e.preventDefault(); post('loudspeaker'); return; }
        if (e.key === (k.volumeDown || '[') || e.key === 'ArrowDown') { e.preventDefault(); post('volume', { delta: -1 }); return; }
        if (e.key === (k.volumeUp || ']') || e.key === 'ArrowUp') { e.preventDefault(); post('volume', { delta: 1 }); return; }
        if (e.key === 'Backspace') post('key');
    });

    document.addEventListener('wheel', (e) => {
        if (!shown) return;
        const now = Date.now();
        if (now - lastWheel < 70) return;
        lastWheel = now;
        post('volume', { delta: e.deltaY < 0 ? 1 : -1 });
    }, { passive: true });

    $('ok').addEventListener('click', tune);
    knob.addEventListener('click', () => post('power'));
    mute.addEventListener('click', () => post('mute'));
    lcd.addEventListener('click', () => { if (state.powered) freq.focus(); });

    window.addEventListener('message', ({ data }) => {
        if (!data || !data.action) return;
        if (data.action === 'sound') { playSound(data.file, data.volume); return; }
        if (data.action === 'close') {
            slideOut();
            typing = false;
            lcd.classList.remove('is-typing');
            freq.blur();
            return;
        }
        const keepInput = data.action === 'state' && document.activeElement === freq && !data.error && data.frequency === state.frequency;
        state = { ...state, ...data };
        if (data.action === 'open') {
            slideIn();
            renderLegend();
            render(false);
            if (data.movement === false) setTimeout(() => { freq.focus(); freq.setSelectionRange(freq.value.length, freq.value.length); }, 30);
            return;
        }
        render(keepInput);
        if (data.error) {
            lcd.classList.remove('is-error');
            void lcd.offsetWidth;
            lcd.classList.add('is-error');
            showFlag(String(data.error).toUpperCase().includes('ENCRYPT') ? 'ENCRYPTED' : 'NO SIGNAL', true, 1800);
        }
        if (data.tx !== undefined) { lcd.classList.toggle('is-tx', !!data.tx); if (!flagTimer) showFlag(data.tx ? 'TX' : '', false, data.tx ? 0 : 1); }
        if (data.rx !== undefined) { lcd.classList.toggle('is-rx', !!data.rx); if (!flagTimer) showFlag(data.rx ? 'RX' : '', false, data.rx ? 0 : 1); }
    });
})();

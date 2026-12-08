// QNow site: language switch, the hero ticket, the visit walkthrough, live numbers.
(() => {
  'use strict';

  const SUPABASE_URL = 'https://drkjmzbsvfnmwbwrddmk.supabase.co';
  // Publishable key: public by design (the app ships it too); it can only call public_stats here.
  const SUPABASE_KEY = 'sb_publishable_6HB4uWxtq7Z_4x6U0wpjaw_EfNXjRKJ';

  const T = {
    en: {
      skip: 'Skip to content', nav_how: 'How it works', nav_business: 'For businesses', nav_download: 'Download',
      hero_title: 'Wait anywhere. We’ll tell you when it’s your turn.',
      hero_lede: 'QNow puts the line at your pharmacy, post office or barber on your phone. Join from wherever you are, watch your place move, and get a notification when you’re next.',
      cta_download: 'Download for Android', cta_how: 'See how a visit goes',
      hero_fine: 'Free. Android 7 and newer. English, French and Arabic.',
      board_label: 'Now serving', ticket_sub: 'Counter queue, Bab Ezzouar', pill_active: 'Active', pill_turn: 'Your turn',
      stub_joined: 'Joined at 09:41', toast_title: 'It’s your turn!', toast_body: 'Pharmacie El Amel is ready for you.', toast_body2: 'Barber Shop is ready for you.',
      ahead_many: n => `${n} people ahead`, ahead_one: '1 person ahead', ahead_next: 'You’re next', ahead_called: 'Head to the counter',
      visit_title: 'A visit with QNow',
      s1_title: 'Find a queue nearby', s1_body: 'The map shows the places around you that run their line on QNow, with how many people are waiting at each one.',
      s2_title: 'Join it from where you are', s2_body: 'One tap gives you a place in line. Your ticket shows your number, how many people are ahead and roughly how long it will take.',
      s3_title: 'Wait wherever you like', s3_body: 'Finish your coffee, run another errand. Your place moves on its own as people are served, live.',
      s4_title: 'Get called', s4_body: 'When two people are left ahead of you, QNow tells you to head over. When the counter is ready, it tells you it’s your turn.',
      biz_title: 'For the people behind the counter',
      biz_lede: 'Open a queue for each counter or service. Your waiting list updates by itself as people join from their phones.',
      f1_t: 'Call and serve', f1_d: 'Call the next person to the counter, mark them served, and the whole line moves up.',
      f2_t: 'People without the app', f2_d: 'Add someone who walked in. They take a place in the same line as everyone else.',
      f3_t: 'Real waiting times', f3_d: 'QNow measures your pace and shows the average wait of the day, so customers get honest estimates.',
      f4_t: 'Closing time', f4_d: 'Pause new arrivals, or close the queue and let everyone still waiting know.',
      lang_title: 'In the language you speak at the counter',
      live: (q, w) => `Right now, <b>${q}</b> ${q === 1 ? 'queue is' : 'queues are'} open on QNow and <b>${w}</b> ${w === 1 ? 'person is' : 'people are'} waiting in them.`,
      dl_title: 'Get QNow for Android', dl_lede: 'QNow isn’t on Google Play yet. Install it straight from here: it takes a minute.',
      dl_size: '20 MB, for most phones made since 2017.', dl_old: 'Older phone? Get the 32-bit version', dl_qr: 'On a computer? Scan this with your phone.',
      i1_t: 'Download the file.', i1_d: 'Tap the button above on your phone.',
      i2_t: 'Allow the install.', i2_d: 'The first time, Android asks you to allow your browser to install apps. Allow it for this file.',
      i3_t: 'Open QNow.', i3_d: 'Create an account as a customer or as a business, and allow notifications so we can call you.',
      foot_made: 'QNow started as an ENSIA student project by a team of four in Algiers, and was rebuilt as QNow 2.0.',
      foot_case: 'Read the case study',
      alt_available: 'QNow map of nearby queues', alt_joined: 'Your place in line: number, people ahead and estimated wait',
      alt_welcome: 'QNow welcome screen', alt_biz_home: 'Your queues, with people waiting and the average wait',
      alt_biz_queue: 'A live waiting list with Serve and Next buttons', alt_qr: 'QR code to open this page on your phone',
    },
    fr: {
      skip: 'Aller au contenu', nav_how: 'Comment ça marche', nav_business: 'Pour les commerces', nav_download: 'Télécharger',
      hero_title: 'Attendez où vous voulez. On vous prévient quand c’est votre tour.',
      hero_lede: 'QNow met la file de votre pharmacie, de la poste ou de votre coiffeur sur votre téléphone. Rejoignez-la d’où vous êtes, suivez votre place et recevez une notification quand vous êtes le prochain.',
      cta_download: 'Télécharger pour Android', cta_how: 'Voir comment ça se passe',
      hero_fine: 'Gratuit. Android 7 et plus. Français, anglais et arabe.',
      board_label: 'En cours', ticket_sub: 'File du comptoir, Bab Ezzouar', pill_active: 'Active', pill_turn: 'Votre tour',
      stub_joined: 'Arrivé à 09:41', toast_title: 'C’est votre tour !', toast_body: 'Pharmacie El Amel vous attend.', toast_body2: 'Barber Shop vous attend.',
      ahead_many: n => `${n} personnes devant vous`, ahead_one: '1 personne devant vous', ahead_next: 'Vous êtes le prochain', ahead_called: 'Présentez-vous au comptoir',
      visit_title: 'Une visite avec QNow',
      s1_title: 'Trouvez une file proche', s1_body: 'La carte montre les lieux autour de vous qui gèrent leur file avec QNow, et combien de personnes attendent dans chacun.',
      s2_title: 'Rejoignez-la d’où vous êtes', s2_body: 'Un geste suffit pour prendre votre place. Votre ticket indique votre numéro, combien de personnes sont devant vous et le temps d’attente estimé.',
      s3_title: 'Attendez où vous voulez', s3_body: 'Finissez votre café, faites une autre course. Votre place avance toute seule, en direct, à chaque client servi.',
      s4_title: 'Soyez appelé', s4_body: 'Quand il ne reste que deux personnes devant vous, QNow vous dit de vous mettre en route. Quand le comptoir est prêt, il vous dit que c’est votre tour.',
      biz_title: 'Pour ceux qui sont derrière le comptoir',
      biz_lede: 'Ouvrez une file par guichet ou par service. Votre liste d’attente se met à jour toute seule quand les clients rejoignent depuis leur téléphone.',
      f1_t: 'Appeler et servir', f1_d: 'Appelez la personne suivante au comptoir, marquez-la servie, et toute la file avance.',
      f2_t: 'Clients sans l’application', f2_d: 'Ajoutez quelqu’un qui est venu sur place. Il prend sa place dans la même file que les autres.',
      f3_t: 'Des attentes réelles', f3_d: 'QNow mesure votre rythme et affiche l’attente moyenne du jour : vos clients ont des estimations honnêtes.',
      f4_t: 'À la fermeture', f4_d: 'Suspendez les arrivées, ou fermez la file en prévenant tous ceux qui attendent encore.',
      lang_title: 'Dans la langue que vous parlez au comptoir',
      live: (q, w) => `En ce moment, <b>${q}</b> ${q === 1 ? 'file est ouverte' : 'files sont ouvertes'} sur QNow et <b>${w}</b> ${w === 1 ? 'personne y attend' : 'personnes y attendent'}.`,
      dl_title: 'QNow pour Android', dl_lede: 'QNow n’est pas encore sur Google Play. Installez-le directement depuis cette page : c’est l’affaire d’une minute.',
      dl_size: '20 Mo, pour la plupart des téléphones depuis 2017.', dl_old: 'Téléphone plus ancien ? Version 32 bits', dl_qr: 'Sur un ordinateur ? Scannez ceci avec votre téléphone.',
      i1_t: 'Téléchargez le fichier.', i1_d: 'Touchez le bouton ci-dessus depuis votre téléphone.',
      i2_t: 'Autorisez l’installation.', i2_d: 'La première fois, Android vous demande d’autoriser votre navigateur à installer des applications. Autorisez-le pour ce fichier.',
      i3_t: 'Ouvrez QNow.', i3_d: 'Créez un compte client ou commerce, et autorisez les notifications pour être appelé.',
      foot_made: 'QNow est né d’un projet d’étudiants de l’ENSIA à Alger, à quatre, puis a été reconstruit en QNow 2.0.',
      foot_case: 'Lire l’étude de cas',
      alt_available: 'Carte QNow des files proches', alt_joined: 'Votre place : numéro, personnes devant vous et attente estimée',
      alt_welcome: 'Écran d’accueil de QNow', alt_biz_home: 'Vos files, avec les personnes en attente et l’attente moyenne',
      alt_biz_queue: 'Une liste d’attente en direct avec les boutons Servir et Suivant', alt_qr: 'QR code pour ouvrir cette page sur votre téléphone',
    },
    ar: {
      skip: 'انتقل إلى المحتوى', nav_how: 'كيف يعمل', nav_business: 'للمحلات', nav_download: 'تحميل',
      hero_title: 'انتظر أينما شئت. سنُعلمك عندما يحين دورك.',
      hero_lede: 'يضع QNow طابور الصيدلية أو البريد أو الحلاق على هاتفك. انضم من مكانك، تابع تقدّمك في الطابور، ويصلك إشعار عندما تكون التالي.',
      cta_download: 'تحميل لأندرويد', cta_how: 'شاهد كيف تجري الزيارة',
      hero_fine: 'مجاني. أندرويد 7 وما فوق. بالعربية والفرنسية والإنجليزية.',
      board_label: 'يُخدم الآن', ticket_sub: 'طابور الشباك، باب الزوار', pill_active: 'نشط', pill_turn: 'دورك',
      stub_joined: 'انضممت على 09:41', toast_title: 'حان دورك!', toast_body: 'صيدلية الأمل بانتظارك.', toast_body2: 'الحلاق بانتظارك.',
      ahead_many: n => `أمامك ${n} أشخاص`, ahead_one: 'أمامك شخص واحد', ahead_next: 'أنت التالي', ahead_called: 'توجّه إلى الشباك',
      visit_title: 'زيارة مع QNow',
      s1_title: 'ابحث عن طابور قريب', s1_body: 'تعرض الخريطة الأماكن القريبة منك التي تنظّم طوابيرها عبر QNow، وعدد المنتظرين في كل منها.',
      s2_title: 'انضم من مكانك', s2_body: 'لمسة واحدة تمنحك مكانًا في الطابور. تذكرتك تعرض رقمك وعدد من أمامك والوقت المتوقع تقريبًا.',
      s3_title: 'انتظر أينما شئت', s3_body: 'أكمل قهوتك أو قضِّ حاجة أخرى. يتقدّم مكانك وحده مع كل زبون يُخدم، مباشرة.',
      s4_title: 'يصلك النداء', s4_body: 'عندما يبقى أمامك شخصان، يُعلمك QNow بالتوجه إلى هناك. وعندما يصبح الشباك جاهزًا، يُعلمك أن دورك قد حان.',
      biz_title: 'لمن يقف خلف الشباك',
      biz_lede: 'افتح طابورًا لكل شباك أو خدمة. تتحدّث قائمة الانتظار وحدها كلما انضم زبون من هاتفه.',
      f1_t: 'المناداة والخدمة', f1_d: 'نادِ الشخص التالي إلى الشباك، سجّل خدمته، فيتقدّم الطابور كله.',
      f2_t: 'زبائن دون التطبيق', f2_d: 'أضف من حضر إلى المحل، فيأخذ مكانه في الطابور نفسه مع الجميع.',
      f3_t: 'أوقات انتظار حقيقية', f3_d: 'يقيس QNow وتيرتك ويعرض متوسط انتظار اليوم، فيحصل زبائنك على تقديرات صادقة.',
      f4_t: 'وقت الإغلاق', f4_d: 'أوقف الانضمام، أو أغلق الطابور مع إبلاغ كل من ما زال ينتظر.',
      lang_title: 'باللغة التي تتحدث بها عند الشباك',
      live: (q, w) => `الآن، عدد الطوابير المفتوحة على QNow: <b>${q}</b>، وعدد المنتظرين فيها: <b>${w}</b>.`,
      dl_title: 'QNow لأندرويد', dl_lede: 'QNow ليس على Google Play بعد. ثبّته مباشرة من هنا، الأمر لا يستغرق سوى دقيقة.',
      dl_size: '20 ميغابايت، لمعظم الهواتف منذ 2017.', dl_old: 'هاتف قديم؟ حمّل نسخة 32 بت', dl_qr: 'على حاسوب؟ امسح هذا الرمز بهاتفك.',
      i1_t: 'حمّل الملف.', i1_d: 'اضغط الزر أعلاه من هاتفك.',
      i2_t: 'اسمح بالتثبيت.', i2_d: 'في المرة الأولى يطلب أندرويد السماح لمتصفحك بتثبيت التطبيقات. اسمح بذلك لهذا الملف.',
      i3_t: 'افتح QNow.', i3_d: 'أنشئ حساب زبون أو حساب محل، واسمح بالإشعارات لنتمكن من مناداتك.',
      foot_made: 'بدأ QNow كمشروع طلبة في ENSIA بالجزائر العاصمة من أربعة أعضاء، ثم أعيد بناؤه في QNow 2.0.',
      foot_case: 'اقرأ دراسة الحالة',
      alt_available: 'خريطة QNow للطوابير القريبة', alt_joined: 'مكانك في الطابور: الرقم وعدد من أمامك والانتظار المتوقع',
      alt_welcome: 'شاشة ترحيب QNow', alt_biz_home: 'طوابيرك مع عدد المنتظرين ومتوسط الانتظار',
      alt_biz_queue: 'قائمة انتظار مباشرة مع زري تمت الخدمة والتالي', alt_qr: 'رمز QR لفتح هذه الصفحة على هاتفك',
    },
  };

  const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let lang = 'en';
  const t = key => T[lang][key] ?? T.en[key];

  // ---------- Language ----------
  function setLang(next) {
    lang = T[next] ? next : 'en';
    document.documentElement.lang = lang;
    document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
    document.querySelectorAll('[data-i18n]').forEach(el => {
      const v = t(el.dataset.i18n);
      if (typeof v === 'string') el.textContent = v;
    });
    document.querySelectorAll('[data-i18n-alt]').forEach(el => { el.alt = t(el.dataset.i18nAlt); });
    document.querySelectorAll('.langs button').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.lang === lang)));
    document.querySelector('.ticket-place').textContent = lang === 'ar' ? 'صيدلية الأمل' : 'Pharmacie El Amel';
    try { localStorage.setItem('qnow.lang', lang); } catch { /* private mode */ }
    renderTicket();
    renderLive();
    syncVisitShot();
  }

  document.querySelectorAll('.langs button').forEach(b => b.addEventListener('click', () => setLang(b.dataset.lang)));

  // ---------- Header ----------
  const bar = document.querySelector('.bar');
  const onScroll = () => bar.classList.toggle('scrolled', scrollY > 8);
  addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  // ---------- Hero ticket ----------
  const ticket = document.getElementById('ticket');
  const posEl = document.getElementById('pos');
  const aheadEl = document.getElementById('ahead');
  const barEl = document.getElementById('bar');
  const pill = document.getElementById('pill');
  const board = document.getElementById('board');
  const toast = document.getElementById('toast');
  const line = document.getElementById('line');

  const START = 4;
  let pos = START;        // 1..4, then "called"
  let called = false;
  let serving = 11;

  function renderTicket() {
    posEl.textContent = String(pos);
    const ahead = pos - 1;
    aheadEl.textContent = called ? t('ahead_called')
      : ahead === 0 ? t('ahead_next')
      : ahead === 1 ? t('ahead_one')
      : t('ahead_many')(ahead);
    barEl.style.width = called ? '100%' : `${((START - pos + 1) / (START + 1)) * 100}%`;
    pill.textContent = called ? t('pill_turn') : t('pill_active');
    ticket.classList.toggle('is-called', called);
    toast.classList.toggle('show', called);
    board.textContent = String(serving);
  }

  function resetLine() {
    line.innerHTML = '';
    for (let i = 0; i < 6; i++) {
      const p = document.createElement('span');
      p.className = 'person' + (i === START - 1 ? ' you' : '');
      line.appendChild(p);
    }
  }

  function stepLine() {
    const first = line.firstElementChild;
    if (!first || first.classList.contains('you')) return;
    first.classList.add('leaving');
    setTimeout(() => {
      first.remove();
      const p = document.createElement('span');
      p.className = 'person';
      p.style.opacity = '0';
      line.appendChild(p);
      requestAnimationFrame(() => { p.style.opacity = ''; });
    }, 600);
  }

  function tick() {
    if (called) {
      called = false;
      pos = START;
      resetLine();
      renderTicket();
      return setTimeout(tick, 2600);
    }
    serving += 1;
    if (pos > 1) {
      pos -= 1;
      stepLine();
      posEl.classList.remove('flip');
      void posEl.offsetWidth;
      posEl.classList.add('flip');
      renderTicket();
      return setTimeout(tick, 2300);
    }
    called = true;
    renderTicket();
    setTimeout(tick, 4200);
  }

  // ---------- Visit walkthrough ----------
  const shot = document.getElementById('visit-shot');
  const steps = [...document.querySelectorAll('.step')];
  let currentShot = 'customer_available';

  function shotFor(name) {
    if (name === 'customer_joined' && lang === 'ar') return 'customer_joined_ar';
    return name;
  }
  function altFor(name) {
    return t({ customer_available: 'alt_available', customer_joined: 'alt_joined' }[name] || 'alt_joined');
  }
  function showShot(name) {
    currentShot = name;
    const src = `/assets/shots/${shotFor(name)}.webp?v=2`;
    if (shot.getAttribute('src') === src) return;
    if (reduceMotion) { shot.src = src; shot.alt = altFor(name); return; }
    shot.classList.add('fading');
    setTimeout(() => {
      shot.src = src;
      shot.alt = altFor(name);
      shot.onload = () => shot.classList.remove('fading');
    }, 200);
  }
  function syncVisitShot() { showShot(currentShot); }

  const io = new IntersectionObserver(entries => {
    entries.forEach(e => {
      if (!e.isIntersecting) return;
      steps.forEach(s => s.classList.toggle('is-on', s === e.target));
      showShot(e.target.dataset.shot);
      shot.closest('.phone').classList.toggle('notify', 'notify' in e.target.dataset);
    });
  }, { rootMargin: '-45% 0px -45% 0px' });
  steps.forEach(s => io.observe(s));

  // ---------- Live numbers ----------
  let stats = null;
  function renderLive() {
    const box = document.getElementById('live');
    if (!stats || !stats.queues_open) { box.hidden = true; return; }
    document.getElementById('live-text').innerHTML = t('live')(stats.queues_open, stats.people_waiting);
    box.hidden = false;
  }
  fetch(`${SUPABASE_URL}/rest/v1/rpc/public_stats`, {
    method: 'POST',
    headers: { apikey: SUPABASE_KEY, 'Content-Type': 'application/json' },
    body: '{}',
  })
    .then(r => (r.ok ? r.json() : null))
    .then(j => { stats = j; renderLive(); })
    .catch(() => { /* the page works without it */ });

  // ---------- Start ----------
  let saved = null;
  try { saved = localStorage.getItem('qnow.lang'); } catch { /* ignore */ }
  const nav = (navigator.language || 'en').slice(0, 2);
  setLang(saved || (T[nav] ? nav : 'en'));
  resetLine();
  renderTicket();
  if (!reduceMotion) setTimeout(tick, 1800);
})();

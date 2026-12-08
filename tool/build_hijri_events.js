/**
 * Builds assets/data/islamicEvents.JSON
 * Historical lines come from Arabic Wikipedia Hijri-day pages.
 * Only the article title (a name) and the year are kept; descriptions are original.
 */
const fs = require('fs');
const path = require('path');

const OUT = path.join('assets', 'data', 'islamicEvents.JSON');
const CACHE = path.join('tool', '.hijri-page-cache.json');
const API = 'https://ar.wikipedia.org/w/api.php';
const UA = 'SirajIslamicApp/1.0 (educational calendar; local dataset build)';

const MONTHS = [
  { ar: 'محرم', en: 'Muharram', wiki: 'محرم' },
  { ar: 'صفر', en: 'Safar', wiki: 'صفر' },
  { ar: 'ربيع الأول', en: "Rabi' al-Awwal", wiki: 'ربيع الأول' },
  { ar: 'ربيع الآخر', en: "Rabi' al-Thani", wiki: 'ربيع الآخر' },
  { ar: 'جمادى الأولى', en: 'Jumada al-Ula', wiki: 'جمادى الأولى' },
  { ar: 'جمادى الآخرة', en: 'Jumada al-Akhirah', wiki: 'جمادى الآخرة' },
  { ar: 'رجب', en: 'Rajab', wiki: 'رجب' },
  { ar: 'شعبان', en: "Sha'ban", wiki: 'شعبان' },
  { ar: 'رمضان', en: 'Ramadan', wiki: 'رمضان' },
  { ar: 'شوال', en: 'Shawwal', wiki: 'شوال' },
  { ar: 'ذو القعدة', en: 'Dhul-Qadah', wiki: 'ذو القعدة' },
  { ar: 'ذو الحجة', en: 'Dhul-Hijjah', wiki: 'ذو الحجة' },
];

const GENERIC = new Set([
  'المسلمون', 'المسلمين', 'مسلمون', 'المسلمين', 'الإسلام', 'اسلام', 'مسلم',
  'المدينة', 'المدينة المنورة', 'مكة', 'مكة المكرمة', 'بغداد', 'دمشق', 'القاهرة',
  'مصر', 'الشام', 'العراق', 'فارس', 'الروم', 'الأندلس', 'الهند', 'اليمن',
  'البصرة', 'الكوفة', 'واسط', 'خراسان', 'المغرب', 'تونس', 'الجزائر', 'الحجاز',
  'نجد', 'عمان', 'البحرين', 'فلسطين', 'القدس', 'حلب', 'الموصل', 'أصفهان',
  'العالم', 'الناس', 'العرب', 'الفرس', 'الترك', 'الصليبيون', 'الصليبيين',
  'المغول', 'التتار', 'الدولة', 'الخلافة', 'الجيش', 'الأسطول',
]);

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

async function wiki(params) {
  const body = new URLSearchParams({ format: 'json', formatversion: '2', origin: '*', ...params });
  let last = 'none';
  for (let attempt = 0; attempt < 8; attempt++) {
    let res;
    try {
      res = await fetch(API, {
        method: 'POST',
        headers: {
          'User-Agent': UA,
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Api-User-Agent': UA,
        },
        body,
      });
    } catch (err) {
      last = err.cause && err.cause.code ? err.cause.code : err.message;
      await sleep(2000 * (attempt + 1));
      continue;
    }
    last = String(res.status);
    if (res.status === 429 || res.status >= 500) {
      await sleep(2000 * (attempt + 1));
      continue;
    }
    const text = await res.text();
    if (!res.ok) throw new Error(`Wikipedia HTTP ${res.status}: ${text.slice(0, 180)}`);
    const json = JSON.parse(text);
    if (json.error) {
      if (json.error.code === 'maxlag') {
        await sleep(3000 * (attempt + 1));
        continue;
      }
      throw new Error(JSON.stringify(json.error));
    }
    return json;
  }
  throw new Error(`Wikipedia request failed after retries (last HTTP ${last})`);
}

function stripTemplates(text) {
  let prev = '';
  let cur = text;
  for (let i = 0; i < 12 && cur !== prev; i++) {
    prev = cur;
    cur = cur.replace(/\{\{[^{}]*\}\}/g, '');
  }
  return cur;
}

function cleanLabel(raw) {
  let s = stripTemplates(raw);
  s = s.replace(/<ref[^>]*\/>/gi, '');
  s = s.replace(/<ref[\s\S]*?<\/ref>/gi, '');
  s = s.replace(/<!--[\s\S]*?-->/g, '');
  s = s.replace(/\[\[(?:ملف|File|Image|صورة):[\s\S]*?\]\]/gi, '');
  s = s.replace(/\[\[(?:تصنيف|Category):[\s\S]*?\]\]/gi, '');
  s = s.replace(/\[\[([^|\]]+)\|([^\]]+)\]\]/g, '$2');
  s = s.replace(/\[\[([^\]]+)\]\]/g, '$1');
  s = s.replace(/'''?/g, '');
  s = s.replace(/<[^>]+>/g, '');
  s = s.replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/&quot;/g, '"');
  s = s.replace(/\s+/g, ' ').trim();
  s = s.replace(/^[\s\-–—:،,]+/, '').replace(/[\s\-–—:،,]+$/, '');
  return s;
}

function extractLinks(raw) {
  const out = [];
  const re = /\[\[([^\]|#]+)(?:#[^\]|]*)?(?:\|([^\]]*))?\]\]/g;
  let m;
  while ((m = re.exec(raw))) {
    const target = m[1].replace(/_/g, ' ').trim();
    if (/^(ملف|file|image|صورة|تصنيف|category):/i.test(target)) continue;
    const label = cleanLabel(m[2] && m[2].trim() ? m[2] : m[1]);
    if (!label) continue;
    out.push({ target, label });
  }
  return out;
}

function isYearLink(link) {
  const t = link.target;
  const l = link.label;
  if (/^\d+\s*(هـ|ه\b|ق\.?\s*ه)/.test(t) || /^\d+\s*(هـ|ه\b)/.test(l)) return true;
  if (/^القرن\b/.test(t)) return true;
  if (/قبل الهجرة/.test(t) || /قبل الهجرة/.test(l)) return true;
  if (/^(تقويم هجري|هجرة)$/.test(t)) return true;
  return false;
}

function yearOf(raw, links) {
  for (const link of links) {
    const m = link.target.match(/^(\d+)\s*ه/) || link.label.match(/^(\d+)\s*ه/);
    if (m) return Number(m[1]);
  }
  const plain = cleanLabel(raw);
  const m = plain.match(/(?:^|\s)(\d{1,4})\s*هـ?/);
  if (m) {
    const n = Number(m[1]);
    if (n > 0 && n < 1600) return n;
  }
  return null;
}

function chooseSubject(links) {
  const candidates = links.filter((l) => !isYearLink(l));
  const specific = candidates.filter((l) => !GENERIC.has(l.label) && !GENERIC.has(l.target));
  const pool = specific.length ? specific : candidates;
  if (!pool.length) return null;
  const named = pool.find((l) =>
    /معركة|غزوة|فتح |صلح|بيعة|خلافة|دولة|مولد|وفاة|استشهاد|معاهدة|حصار|وقعة|مجلس|جامع|مسجد/.test(
      l.label,
    ),
  );
  const pick = named || pool[0];
  const label = pick.label;
  const words = label.split(/\s+/);
  if (words.length > 14 || label.length > 90) return null;
  if (label.length < 2) return null;
  return pick;
}

function sectionBody(wikitext, title) {
  const re = new RegExp(
    `==+\\s*${title}\\s*==+\\s*\\n([\\s\\S]*?)(?=\\n==[^=]|$)`,
  );
  const m = wikitext.match(re);
  return m ? m[1] : '';
}

function bullets(body) {
  return body
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line.startsWith('* ') && !line.startsWith('**') && !line.startsWith('*:'));
}

function parseSection(body, kind) {
  const found = [];
  for (const line of bullets(body)) {
    const links = extractLinks(line);
    const subject = chooseSubject(links);
    if (!subject) continue;
    const year = yearOf(line, links);
    found.push({
      kind,
      titleAr: subject.label,
      article: subject.target,
      hijriYear: year,
    });
  }
  return found;
}

function dateCopy(day, monthIndex, year, kind, titleAr, titleEn) {
  const monthAr = MONTHS[monthIndex - 1].ar;
  const monthEn = MONTHS[monthIndex - 1].en;
  const yearAr = year ? ` سنة ${year} هـ` : '';
  const yearEn = year ? ` ${year} AH` : '';
  const nameEn = titleEn || titleAr;
  if (kind === 'birth') {
    return {
      details_ar: `وُلد ${titleAr} في ${day} ${monthAr}${yearAr}.`,
      details: `${nameEn} was born on ${day} ${monthEn}${yearEn}.`,
    };
  }
  if (kind === 'death') {
    return {
      details_ar: `تُوفي ${titleAr} في ${day} ${monthAr}${yearAr}.`,
      details: `${nameEn} died on ${day} ${monthEn}${yearEn}.`,
    };
  }
  return {
    details_ar: `${titleAr} من وقائع ${day} ${monthAr}${yearAr}.`,
    details: `${nameEn} is recorded on ${day} ${monthEn}${yearEn}.`,
  };
}

function observances() {
  const items = [];
  const add = (month, day, title, titleAr, details, detailsAr) => {
    items.push({
      hijri_month: month,
      hijri_day: day,
      hijri_year: null,
      kind: 'observance',
      title,
      title_ar: titleAr,
      details,
      details_ar: detailsAr,
      article: null,
    });
  };

  add(
    1, 1,
    'Hijri New Year',
    'رأس السنة الهجرية',
    'The first day of the Hijri year, counted from the Prophet’s migration from Mecca to Medina.',
    'أول أيام السنة الهجرية، وتبدأ من هجرة النبي صلى الله عليه وسلم من مكة إلى المدينة.',
  );
  add(
    1, 10,
    'Day of Ashura',
    'يوم عاشوراء',
    'The Prophet fasted on Ashura and taught his companions to fast it, in thanks for the deliverance of Moses and the Children of Israel.',
    'صام النبي صلى الله عليه وسلم يوم عاشوراء ورغّب في صيامه، شكرًا لنجاة موسى عليه السلام وبني إسرائيل.',
  );
  add(
    3, 12,
    'The Prophet’s Mawlid',
    'المولد النبوي',
    'Many Muslims remember the birth of the Prophet Muhammad on this date. Historians differ on the exact day of his birth.',
    'يذكر كثير من المسلمين مولد النبي محمد صلى الله عليه وسلم في هذا التاريخ، وقد اختلف أهل السير في تحديد يوم مولده.',
  );
  add(
    7, 27,
    "Isra and Mi'raj",
    'الإسراء والمعراج',
    'This night is traditionally linked with the Prophet’s night journey from Mecca to Jerusalem and his ascent. Scholars differ on the exact date.',
    'تُنسب إلى هذه الليلة عادةً ذكرى الإسراء بالنبي صلى الله عليه وسلم من مكة إلى بيت المقدس والمعراج، وقد اختلف العلماء في تحديد تاريخها.',
  );
  add(
    8, 15,
    'Mid-Shaban',
    'النصف من شعبان',
    'The middle night of Shaban, which many Muslims spend in worship. Reports about a special virtue for this night differ in strength.',
    'ليلة النصف من شعبان، يحييها كثير من المسلمين بالعبادة، والأحاديث الواردة في فضلها تتفاوت في قوتها.',
  );
  add(
    9, 1,
    'Beginning of Ramadan',
    'بداية شهر رمضان',
    'The first day of Ramadan, the month in which fasting is prescribed for Muslims.',
    'أول أيام شهر رمضان، وهو الشهر الذي فُرض على المسلمين صيامه.',
  );
  for (const day of [21, 23, 25, 27, 29]) {
    add(
      9, day,
      'A night to seek Laylat al-Qadr',
      'ليلة يُتحرى فيها ليلة القدر',
      'One of the odd nights in the last ten days of Ramadan. The Prophet told his companions to seek Laylat al-Qadr on these nights.',
      'إحدى الليالي الوتر في العشر الأواخر من رمضان. أمر النبي صلى الله عليه وسلم بالتماس ليلة القدر في هذه الليالي.',
    );
  }
  add(
    10, 1,
    'Eid al-Fitr',
    'عيد الفطر',
    'The festival that follows the completion of the Ramadan fast.',
    'العيد الذي يأتي بعد إتمام صيام شهر رمضان.',
  );
  add(
    10, 2,
    'The six days of Shawwal',
    'ست من شوال',
    'After Eid al-Fitr, fasting six days in Shawwal is a recommended act. The Prophet said it is like fasting the whole year when joined with Ramadan.',
    'بعد عيد الفطر يُستحب صيام ستة أيام من شوال. قال النبي صلى الله عليه وسلم إن صيامها مع رمضان كصيام الدهر.',
  );
  add(
    12, 8,
    'Day of Tarwiyah',
    'يوم التروية',
    'The day pilgrims go out to Mina, before the standing at Arafah.',
    'اليوم الذي يتوجه فيه الحجاج إلى منى، قبل الوقوف بعرفة.',
  );
  add(
    12, 9,
    'Day of Arafah',
    'يوم عرفة',
    'The day of standing at Arafah during Hajj. Fasting it is recommended for Muslims who are not performing Hajj.',
    'يوم الوقوف بعرفة في الحج، ويُستحب صيامه لمن لم يكن حاجًّا.',
  );
  add(
    12, 10,
    'Eid al-Adha',
    'عيد الأضحى',
    'The festival of sacrifice. Pilgrims offer their sacrifice on this day in Mina.',
    'عيد الأضحى، وفيه ينحر الحجاج هديهم في منى.',
  );
  for (const [day, orderAr, orderEn] of [
    [11, 'أول', 'first'],
    [12, 'ثاني', 'second'],
    [13, 'ثالث', 'third'],
  ]) {
    add(
      12, day,
      `Days of Tashreeq (${orderEn} day)`,
      `أيام التشريق (اليوم ${orderAr})`,
      'One of the three days after Eid al-Adha. The Prophet described them as days of eating, drinking, and remembering Allah.',
      'أحد الأيام الثلاثة بعد عيد الأضحى. وصفها النبي صلى الله عليه وسلم بأنها أيام أكل وشرب وذكر لله.',
    );
  }
  for (let month = 1; month <= 12; month++) {
    for (const day of [13, 14, 15]) {
      add(
        month, day,
        'The white days',
        'أيام البيض',
        'The 13th, 14th, and 15th of the lunar month. The Prophet encouraged fasting these three days each month.',
        'الثالث عشر والرابع عشر والخامس عشر من الشهر القمري. رغّب النبي صلى الله عليه وسلم في صيام هذه الأيام الثلاثة من كل شهر.',
      );
    }
  }
  return items;
}

async function fetchPages() {
  const titles = [];
  for (let month = 1; month <= 12; month++) {
    for (let day = 1; day <= 30; day++) {
      titles.push({ month, day, title: `${day} ${MONTHS[month - 1].wiki}` });
    }
  }
  const pages = new Map();
  if (fs.existsSync(CACHE)) {
    const cached = JSON.parse(fs.readFileSync(CACHE, 'utf8'));
    for (const [key, value] of Object.entries(cached)) pages.set(key, value);
  }
  const chunk = 3;
  for (let i = 0; i < titles.length; i += chunk) {
    const group = titles.slice(i, i + chunk).filter((g) => !pages.has(`${g.month}-${g.day}`));
    if (!group.length) continue;
    const json = await wiki({
      action: 'query',
      prop: 'revisions',
      rvprop: 'content',
      rvslots: 'main',
      redirects: '1',
      titles: group.map((g) => g.title).join('|'),
    });
    const byTitle = new Map();
    for (const page of json.query.pages) {
      if (page.missing) continue;
      const content = page.revisions && page.revisions[0] && page.revisions[0].slots.main.content;
      if (content) byTitle.set(page.title, content);
    }
    const redirects = new Map();
    for (const r of json.query.redirects || []) redirects.set(r.from, r.to);
    for (const g of group) {
      const resolved = redirects.get(g.title) || g.title;
      const content = byTitle.get(resolved) || byTitle.get(g.title);
      if (content) pages.set(`${g.month}-${g.day}`, content);
    }
    fs.writeFileSync(CACHE, JSON.stringify(Object.fromEntries(pages)));
    process.stdout.write(`\rpages ${pages.size}/${titles.length}`);
    await sleep(1200);
  }
  process.stdout.write('\n');
  return pages;
}

async function englishTitles(articles) {
  const list = [...articles];
  const map = new Map();
  const chunk = 20;
  for (let i = 0; i < list.length; i += chunk) {
    const group = list.slice(i, i + chunk);
    const json = await wiki({
      action: 'query',
      prop: 'langlinks',
      lllang: 'en',
      lllimit: '1',
      redirects: '1',
      titles: group.join('|'),
    });
    const redirects = new Map();
    for (const r of json.query.redirects || []) redirects.set(r.from, r.to);
    for (const page of json.query.pages) {
      const en = page.langlinks && page.langlinks[0] && page.langlinks[0].title;
      if (!en) continue;
      const cleaned = en.replace(/\s*\([^)]*\)\s*$/, '').trim();
      map.set(page.title, cleaned);
      for (const [from, to] of redirects) {
        if (to === page.title) map.set(from, cleaned);
      }
    }
    process.stdout.write(`\rlang ${Math.min(i + chunk, list.length)}/${list.length}`);
    await sleep(500);
  }
  process.stdout.write('\n');
  return map;
}

async function main() {
  const pages = await fetchPages();
  const historical = [];
  const empty = [];
  for (let month = 1; month <= 12; month++) {
    for (let day = 1; day <= 30; day++) {
      const text = pages.get(`${month}-${day}`);
      if (!text) {
        empty.push(`${day} ${MONTHS[month - 1].en}`);
        continue;
      }
      const events = parseSection(sectionBody(text, 'أحداث'), 'event');
      const deaths = parseSection(sectionBody(text, 'وفيات'), 'death');
      const births = parseSection(sectionBody(text, 'مواليد'), 'birth');
      const picked = [...events.slice(0, 6), ...deaths.slice(0, 2), ...births.slice(0, 2)];
      const seen = new Set();
      for (const item of picked) {
        const key = `${item.kind}|${item.titleAr}`;
        if (seen.has(key)) continue;
        seen.add(key);
        historical.push({ ...item, hijri_month: month, hijri_day: day });
      }
      if (!picked.length) empty.push(`${day} ${MONTHS[month - 1].en} (no items)`);
    }
  }

  const articles = new Set(historical.map((e) => e.article).filter(Boolean));
  const en = await englishTitles(articles);

  let id = 1;
  const events = [];
  const push = (item) => {
    const titleEn = item.title || (item.article ? en.get(item.article) : '') || '';
    const copy = item.details
      ? { details: item.details, details_ar: item.details_ar }
      : dateCopy(item.hijri_day, item.hijri_month, item.hijriYear, item.kind, item.titleAr, titleEn);
    events.push({
      id: id++,
      title: item.title || titleEn,
      title_ar: item.title_ar || item.titleAr,
      details: copy.details,
      details_ar: copy.details_ar,
      hijri_date: String(item.hijriYear || ''),
      gregorian_date: '',
      hijri_month: item.hijri_month,
      hijri_day: item.hijri_day,
      hijri_year: item.hijriYear || null,
      kind: item.kind,
    });
  };

  for (const item of observances()) push(item);
  for (const item of historical) push(item);

  const covered = new Set(events.map((e) => `${e.hijri_month}-${e.hijri_day}`));
  let missingDays = 0;
  for (let m = 1; m <= 12; m++) {
    for (let d = 1; d <= 30; d++) if (!covered.has(`${m}-${d}`)) missingDays++;
  }

  const payload = { calendar: 'hijri-day', events };
  fs.writeFileSync(OUT, JSON.stringify(payload));
  console.log(JSON.stringify({
    events: events.length,
    observances: observances().length,
    historical: historical.length,
    pages: pages.size,
    missingDays,
    emptySample: empty.slice(0, 25),
    bytes: fs.statSync(OUT).size,
  }, null, 2));
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

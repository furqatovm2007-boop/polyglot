/* Til va tungi rejim. Matnlar o'zbekcha yoziladi, ekranga chiqishda tarjima qilinadi (lug'at: lang.txt) */
const DICT=@@DICT@@,PREF={lang:'uz',theme:'auto',deco:'on'};try{Object.assign(PREF,JSON.parse(localStorage.getItem('polyglot-pref')||'{}'))}catch(e){}
const L=()=>PREF.lang==='en'?0:1,EN_M=['January','February','March','April','May','June','July','August','September','October','November','December'],RU_M=['январь','февраль','март','апрель','май','июнь','июль','август','сентябрь','октябрь','ноябрь','декабрь'],RU_G=['января','февраля','марта','апреля','мая','июня','июля','августа','сентября','октября','ноября','декабря'],UZ_M=['yanvar','fevral','mart','aprel','may','iyun','iyul','avgust','sentabr','oktabr','noyabr','dekabr'],MR=UZ_M.join('|');
const num=x=>+String(x).replace(/\D/g,''),ru=(n,a,b,c)=>{n=num(n);const d=n%10,h=n%100;return d===1&&h!==11?a:d>1&&d<5&&(h<12||h>14)?b:c},en=(n,a)=>num(n)===1?a:a+'s';
const N='([\\d\\s\\u00a0]+)',RX=(s,e,r)=>[RegExp('^'+s+'$'),e,r];
const WDN={Du:['Mon','Пн'],Sesh:['Tue','Вт'],Chor:['Wed','Ср'],Pay:['Thu','Чт'],Jum:['Fri','Пт'],Shan:['Sat','Сб'],Yak:['Sun','Вс']},wdT=i=>a=>a.split('-').map(x=>WDN[x][i]).join('-');
const RULES=[RX('(\\d+) ta savol',a=>`${a} ${en(a,'question')}`,a=>`${a} ${ru(a,'вопрос','вопроса','вопросов')}`),RX('(\\d+) daqiqa',a=>`${a} min`,a=>`${a} мин.`),RX('(\\d+) daqiqada',a=>`in ${a} min`,a=>`за ${a} мин.`),RX('(\\d+) ta to‘g‘ri',a=>`${a} correct`,a=>`верно: ${a}`),RX('(\\d+) ta xato',a=>`${a} wrong`,a=>`ошибок: ${a}`),
 RX('([\\d–]+) ta: (\\d) baho',(a,b)=>`${a}: grade ${b}`,(a,b)=>`${a}: оценка ${b}`),RX('(\\d+)-savol',a=>`Question ${a}`,a=>`Вопрос ${a}`),RX('(\\d+)-savol matnini yozing\\.',a=>`Write the text of question ${a}.`,a=>`Напишите текст вопроса ${a}.`),RX('(\\d+)-savolda kamida 2 ta variant yozing\\.',a=>`Question ${a} needs at least 2 options.`,a=>`В вопросе ${a} нужно минимум 2 варианта.`),RX('(\\d+)-savolda to‘g‘ri javobni belgilang\\.',a=>`Mark the correct answer in question ${a}.`,a=>`Отметьте верный ответ в вопросе ${a}.`),
 RX('([A-F]) variant',a=>`Option ${a}`,a=>`Вариант ${a}`),RX('To‘g‘ri javob: ([A-F])',a=>`Correct answer: ${a}`,a=>`Верный ответ: ${a}`),RX('To‘g‘ri topganlar: (.+)',a=>`Answered correctly: ${a}`,a=>`Ответили верно: ${a}`),RX('(\\d+) ta savol qo‘shildi',a=>`${a} ${en(a,'question')} added`,a=>`Добавлено вопросов: ${a}`),RX('(\\d+) ta savol qo‘shildi, (\\d+) tasida to‘g‘ri javobni belgilang',(a,b)=>`${a} ${en(a,'question')} added, mark the correct answer in ${b}`,(a,b)=>`Добавлено вопросов: ${a}, отметьте верный ответ в ${b}`),RX('(\\d+) ta savolga javob bermadingiz\\.',a=>`You left ${a} ${en(a,'question')} unanswered.`,a=>`Вы не ответили на вопросы: ${a}.`),RX('Test: (\\d) baho',a=>`Test: grade ${a}`,a=>`Тест: оценка ${a}`),
 RX('(\\d+) kun qoldi',a=>`${a} ${en(a,'day')} left`,a=>`через ${a} ${ru(a,'день','дня','дней')}`),RX('((?:Du|Sesh|Chor|Pay|Jum|Shan|Yak)(?:-(?:Sesh|Chor|Pay|Jum|Shan|Yak))*)',wdT(0),wdT(1)),RX('− (.+\\sso‘m)',a=>`− ${tr(a)}`,a=>`− ${tr(a)}`),RX('−(.+\\sso‘m)',a=>`−${tr(a)}`,a=>`−${tr(a)}`),
 RX('(\\d+)% chegirma',a=>`${a}% discount`,a=>`скидка ${a}%`),RX('(\\d+-\\S+)dan',a=>`from ${tr(a)}`,a=>`с ${tr(a)}`),
 RX('(.+\\sso‘m) / bola',a=>`${tr(a)} per student`,a=>`${tr(a)} за ученика`),
 RX('Har boladan (.+\\sso‘m):',a=>`${tr(a)} per student:`,a=>`${tr(a)} за ученика:`),
 RX('Tushumdan (\\d+)%:',a=>`${a}% of income:`,a=>`${a}% от поступлений:`),
 RX('(\\S+ \\d{4}) oyidan boshlab amal qiladi, oldingi oylar o‘zgarmaydi\\.',a=>`Applies from ${tr(a)}; earlier months do not change.`,a=>`Действует начиная с месяца: ${tr(a)}. Прошлые месяцы не меняются.`),
 RX('(.+): (.+\\sso‘m), (\\d+-\\S+)\\.',(a,b,c)=>`${a}: ${tr(b)}, ${tr(c)}.`,(a,b,c)=>`${a}: ${tr(b)}, ${tr(c)}.`),
 RX('(\\S+ \\d{4}) uchun:',a=>`For ${tr(a)}:`,a=>`За ${tr(a)}:`),
 RX('\\((\\d+-\\S+)dan, (\\d+) kun(, 1-kun bepul)?\\)',(a,b,c)=>`(from ${tr(a)}, ${b} ${en(b,'day')}${c?', first day free':''})`,(a,b,c)=>`(с ${tr(a)}, ${b} ${ru(b,'день','дня','дней')}${c?', первый день бесплатно':''})`),
 RX('(\\S+ \\d{4}) uchun (.+\\sso‘m)',(a,b)=>`${tr(b)} towards ${tr(a)}`,(a,b)=>`${tr(b)} в счёт: ${tr(a)}`),
 RX('Salom, (.+)!',a=>`Hello, ${a}!`,a=>`Привет, ${a}!`),
 RX('(\\d+)-filial',a=>`Branch ${a}`,a=>`Филиал ${a}`),
 RX(N+' ta o‘quvchi|'+N+' o‘quvchi',(a,b)=>`${a||b} ${en(a||b,'student')}`,(a,b)=>`${a||b} ${ru(a||b,'ученик','ученика','учеников')}`),
 RX('(Click|Payme) orqali to‘lov tez orada ishga tushadi\\. Hozircha markazda to‘lang\\.',a=>`Payment by ${a} is coming soon. For now, pay at the centre.`,a=>`Оплата через ${a} скоро заработает. Пока оплачивайте в центре.`),
 RX('(Click|Payme) kalitlari serverdan o‘chiriladi\\.',a=>`The ${a} keys will be deleted from the server.`,a=>`Ключи ${a} будут удалены с сервера.`),
 RX('Ulangan: (\\d+) kishi',a=>`Connected: ${a}`,a=>`Подключено: ${a} чел.`),
 RX('(.+) bo‘yicha Telegram xabarlari hech kimga bormaydi\\.',a=>`Nobody will get Telegram messages about ${a}.`,a=>`Никто не будет получать сообщения в Telegram об ученике ${a}.`),
 RX(N+' kishi',a=>`${a} ${en(a,'student')}`,a=>`${a} чел.`),
 RX(N+' guruh',a=>`${a} ${en(a,'group')}`,a=>`${a} ${ru(a,'группа','группы','групп')}`),
 RX('davomat (\\d+)%',a=>`attendance ${a}%`,a=>`посещаемость ${a}%`),
 RX('(\\d+)-o‘rin(.*)',(a,b)=>`#${a}${b}`,(a,b)=>`${a} место${b}`),
 RX(N+' dona bor',a=>`${a} in stock`,a=>`в наличии: ${a}`),
 RX(N+' ta bo‘sh',a=>`${a} free`,a=>`свободно: ${a}`),
 RX('masalan (\\d+)',a=>`e.g. ${a}`,a=>`например ${a}`),
 RX(N+' yetmaydi',a=>`${a} short`,a=>`не хватает ${a}`),
 RX(N+' coin yetmaydi',a=>`${a} more coins needed`,a=>`не хватает ${a} коинов`),
 RX(N+' coin',a=>`${a} ${en(a,'coin')}`,a=>`${a} ${ru(a,'коин','коина','коинов')}`),
 RX('([\\d,]+) ball \\((\\d) baho\\)',(a,b)=>`${a} points (grade ${b})`,(a,b)=>`${a} ${a.includes(',')?'балла':ru(a,'балл','балла','баллов')} (оценка ${b})`),
 RX('([\\d,]+) ball',a=>`${a} points`,a=>`${a} ${a.includes(',')?'балла':ru(a,'балл','балла','баллов')}`),
 RX('(\\d) baho',a=>`Grade ${a}`,a=>`Оценка ${a}`),
 RX('(\\d+) / (\\d+) dars',(a,b)=>`${a} / ${b} lessons`,(a,b)=>`${a} / ${b} уроков`),
 RX('(\\d+%) \\((\\d+/\\d+) dars\\)',(a,b)=>`${a} (${b} lessons)`,(a,b)=>`${a} (${b} уроков)`),
 RX('(\\d+) yangi buyurtma',a=>`${a} new ${en(a,'order')}`,a=>`новых заказов: ${a}`),
 RX('Hammasi \\((\\d+)\\)',a=>`Show all (${a})`,a=>`Все (${a})`),
 RX('(.+) / oy',a=>`${tr(a)} / month`,a=>`${tr(a)} / мес.`),
 RX('(.+) \\(siz\\)',a=>`${tr(a)} (you)`,a=>`${tr(a)} (вы)`),RX('(.+) \\(sizniki\\)',a=>`${tr(a)} (yours)`,a=>`${tr(a)} (ваш)`),
 RX('(.+) \\(qarz '+N+'\\)',(a,b)=>`${a} (owes ${b})`,(a,b)=>`${a} (долг ${b})`),
 RX('\\(guruh narxi (.+), chegirma (\\d+)%\\)',(a,b)=>`(group price ${tr(a)}, discount ${b}%)`,(a,b)=>`(цена группы ${tr(a)}, скидка ${b}%)`),
 RX('(\\d+) baho, coin',a=>`Grade ${a}, coins`,a=>`Оценка ${a}, коинов`),RX('(.+), coin',a=>`${tr(a)}, coins`,a=>`${tr(a)}, коинов`),RX('(.+), ball',a=>`${a}, points`,a=>`${a}, балл`),
 RX('(\\d+) band\\.',a=>`${a} is taken.`,a=>`${a} занят.`),
 RX('Topshirilmagani (\\d+) ta, har biri 0 ball',a=>`Not submitted: ${a}, 0 points each`,a=>`Не сдано: ${a}, по 0 баллов`),
 RX('Imtihonga kirish va keyingi darajaga o‘tish uchun kamida (\\d+) ball',a=>`At least ${a} points to take the exam and move to the next level`,a=>`Для допуска к экзамену и перехода на следующий уровень нужно не менее ${a} баллов`),
 RX('O‘rtachasi (\\d+) dan past o‘quvchi imtihonga kirmaydi va keyingi darajaga o‘tolmaydi\\.',a=>`Students with an average below ${a} are not admitted to the exam and cannot move to the next level.`,a=>`Ученики со средним баллом ниже ${a} не допускаются к экзамену и не переходят на следующий уровень.`),
 RX('(\\d+) ball va undan yuqori',a=>`${a} points or more`,a=>`${a} баллов и выше`),RX('(\\d+) balldan past',a=>`Below ${a} points`,a=>`Ниже ${a} баллов`),
 RX('Darsdagi o‘rtacha bali (\\d+)\\. Keyingi darajaga o‘tish uchun kamida 60 ball kerak\\.',a=>`The class average is ${a}. At least 60 points are needed to move to the next level.`,a=>`Средний балл на уроках: ${a}. Для перехода на следующий уровень нужно не менее 60 баллов.`),
 RX('O‘rtachasi 60 dan past, keyingi darajaga o‘tolmaydi: (.+)\\. Avval ularni boshqa guruhga o‘tkazing\\.',a=>`Average below 60, cannot move to the next level: ${a}. Move them to another group first.`,a=>`Средний балл ниже 60, перейти на следующий уровень нельзя: ${a}. Сначала переведите их в другую группу.`),
 RX('Imtihonga kirish uchun kamida (\\d+) ball',a=>`At least ${a} points to take the exam`,a=>`Для допуска к экзамену нужно не менее ${a} баллов`),
 RX('O‘rtachasi (\\d+) dan past o‘quvchi imtihonga kirmaydi\\.',a=>`Students with an average below ${a} are not admitted to the exam.`,a=>`Ученики со средним баллом ниже ${a} не допускаются к экзамену.`),
 RX('Darsga keldi: (\\d+), kechikdi: (\\d+)\\. Ball: 90–100 uchun (\\d+), 70–89 uchun (\\d+), 60–69 uchun (\\d+), 60 dan past uchun (\\d+) coin\\.',(a,b,c,d,e,f)=>`Attended: ${a}, late: ${b}. Points: 90–100 gives ${c}, 70–89 gives ${d}, 60–69 gives ${e}, below 60 gives ${f} coins.`,(a,b,c,d,e,f)=>`Был(а) на уроке: ${a}, опоздал(а): ${b}. Баллы: 90–100: ${c}, 70–89: ${d}, 60–69: ${e}, ниже 60: ${f} коинов.`),
 RX('Uy vazifasi va test: 90–100 uchun (\\d+), 70–89 uchun (\\d+), 60–69 uchun (\\d+), 60 dan past uchun (\\d+) coin\\.',(c,d,e,f)=>`Homework and tests: 90–100 gives ${c}, 70–89 gives ${d}, 60–69 gives ${e}, below 60 gives ${f} coins.`,(c,d,e,f)=>`Домашнее задание и тесты: 90–100: ${c}, 70–89: ${d}, 60–69: ${e}, ниже 60: ${f} коинов.`),
 RX('Bu guruhning dars kunlari: (.+)\\. Tanlangan sana dars kuni emas\\.',a=>`This group has lessons on ${tr(a)}. The chosen date is not a lesson day.`,a=>`Дни уроков этой группы: ${tr(a)}. В выбранную дату урока нет.`),
 RX('\\(ID (\\d+)\\) akkaunti butunlay o‘chadi: login-paroli, baholari, davomati va coinlari\\. Endi dasturga kira olmaydi va buni qaytarib bo‘lmaydi\\.',a=>`(ID ${a}): the account will be deleted for good, with its login, grades, attendance and coins. They will not be able to log in, and this cannot be undone.`,a=>`(ID ${a}): аккаунт будет удалён навсегда вместе с логином, оценками, посещаемостью и коинами. Войти будет нельзя, отменить это невозможно.`),
 RX('(.+) dasturga shu bilan kiradi\\. Parol faqat hozir ko‘rinadi:',a=>`${a} logs in with this. The password is shown only now:`,a=>`${a} входит с этими данными. Пароль виден только сейчас:`),
 RX('(.+) uchun yangi parol yaratiladi, eskisi ishlamay qoladi\\. Login:',a=>`A new password will be created for ${a}; the old one will stop working. Login:`,a=>`Для ${a} будет создан новый пароль, старый перестанет работать. Логин:`),
 RX('(.+) uchun '+N+' coin yechiladi\\. Sovg‘ani filialdan olasiz\\.',(a,b)=>`${a} costs ${b} coins. You pick up the gift at your branch.`,(a,b)=>`${a}: спишется ${b} коинов. Подарок заберёте в филиале.`),
 RX(', narxi '+N+' coin\\. Eski (\\d+) raqamingiz qaytarilmaydi va boshqa hech kimga berilmaydi\\.',(a,b)=>`, price ${a} coins. You will not get your old number ${b} back, and no one else will get it.`,(a,b)=>`, цена ${a} коинов. Старый номер ${b} не вернётся и никому другому не достанется.`),
 RX(N+' coin o‘quvchiga qaytadi\\.',a=>`${a} coins go back to the student.`,a=>`${a} коинов вернутся ученику.`),
 RX('(.+) do‘kondan olinadi\\. Oldingi xaridlar saqlanadi\\.',a=>`${a} will be removed from the shop. Past purchases are kept.`,a=>`${a} исчезнет из магазина. Прошлые покупки сохранятся.`),
 RX('(.+) endi dasturga kira olmaydi\\. U kiritgan ma’lumotlar qoladi\\.',a=>`${a} will no longer be able to log in. The data they entered stays.`,a=>`${a} больше не сможет войти. Внесённые данные останутся.`),
 RX('(.+) va uning davomati, vazifalari o‘chadi\\.',a=>`${a} with its attendance and homework will be deleted.`,a=>`${a} будет удалена вместе с посещаемостью и заданиями.`),
 RX('(.+) leveli va undagi kitoblar o‘chadi\\.',a=>`Level ${a} and its books will be deleted.`,a=>`Уровень ${a} и его книги будут удалены.`),
 RX('(.+) levelidan o‘chadi va o‘quvchilarga ko‘rinmaydi\\.',a=>`${a} will be removed from its level and hidden from students.`,a=>`${a}: книга будет удалена с уровня и не видна ученикам.`),
 RX(N+' ta tekshirilmagan',a=>`${a} to grade`,a=>`не проверено: ${a}`),RX(N+' ta topshirilmagan',a=>`${a} to do`,a=>`не сдано: ${a}`),
 RX('Qisman: (.+)',a=>`Partly: ${a}`,a=>`Частично: ${a}`),RX('(.+) oxirigacha to‘langan',a=>`Paid through ${tr(a)}`,a=>`Оплачено включительно по ${tr(a)}`),RX('Qarz \\+ (\\d+) oy oldindan',a=>`Debt + ${a} ${en(a,'month')} ahead`,a=>`Долг + ${a} мес. вперёд`),
 RX('(.+)-bet',a=>`p. ${a}`,a=>`стр. ${a}`),RX('([\\d,]+) MB',a=>`${a.replace(',','.')} MB`,a=>`${a} МБ`),RX('(\\d+) KB',a=>`${a} KB`,a=>`${a} КБ`),RX('Fayl (\\d+) MB dan oshmasin\\.',a=>`The file must be no larger than ${a} MB.`,a=>`Файл должен быть не больше ${a} МБ.`),
 RX('(.+)\\. O‘quvchining qarzi shunga qarab qayta hisoblanadi\\.',a=>`${tr(a)}. The student's debt will be recalculated.`,a=>`${tr(a)}. Долг ученика будет пересчитан.`)];
function tr(s){const m=/^([\s·›]*)([\s\S]*?)([\s·›]*)$/.exec(s),x=m[2];if(!x)return s;return m[1]+tr1(x)+m[3]}
function tr1(x){const i=L(),d=DICT[x];if(d)return d[i];
 for(const r of RULES){const m=r[0].exec(x);if(m)return r[i+1](...m.slice(1))}
 for(const sep of[' · ',': ',', '])if(x.includes(sep)){const p=x.split(sep),q=p.map(tr);if(q.some((y,k)=>y!==p[k]))return q.join(sep)}
 if(x.endsWith(':')){const y=tr1(x.slice(0,-1));if(y!==x.slice(0,-1))return y+':'}
 return x.replace(RegExp('(\\d+)-('+MR+')','g'),(_,a,b)=>a+' '+(i?RU_G:EN_M)[UZ_M.indexOf(b)]).replace(RegExp('\\b('+MR+')(?= \\d{4})','g'),b=>(i?RU_M:EN_M)[UZ_M.indexOf(b)]).replace(/so‘m/g,i?'сум':'UZS')}
const SRC=new WeakMap(),ATT=['placeholder','aria-label','title'];
function trOne(o,k,get,set){let r=SRC.get(o);if(!r)SRC.set(o,r={});const cur=get(),q=r[k],src=q&&q.out===cur?q.src:cur,out=PREF.lang==='uz'?src:tr(src);r[k]={src,out};if(out!==cur)set(out)}
function trNode(n){if(n.nodeType===3){if(/\p{L}/u.test(n.nodeValue)&&!/^(SCRIPT|STYLE|TEXTAREA)$/.test(n.parentNode?.nodeName||''))trOne(n,'t',()=>n.nodeValue,v=>{n.nodeValue=v})}
 else if(n.nodeType===1){for(const a of ATT)if(n.hasAttribute(a))trOne(n,a,()=>n.getAttribute(a),v=>n.setAttribute(a,v));for(const c of n.childNodes)trNode(c)}}
new MutationObserver(ms=>{if(PREF.lang==='uz')return;for(const m of ms)if(m.type==='characterData')trNode(m.target);else for(const n of m.addedNodes)if(n.isConnected)trNode(n)}).observe(document.body,{childList:true,subtree:true,characterData:true});
const DARK=matchMedia('(prefers-color-scheme:dark)');
function applyPref(){const h=document.documentElement,k=PREF.theme==='dark'||(PREF.theme==='auto'&&DARK.matches);h.dataset.theme=k?'dark':'light';document.querySelector('meta[name=theme-color]').content=k?'#162130':'#ffffff';h.lang=PREF.lang;season();trNode(document.body);document.querySelectorAll('[data-act=pref]').forEach(b=>b.setAttribute('aria-pressed',PREF[b.dataset.id]===b.dataset.v))}
DARK.addEventListener('change',applyPref);
const prefHtml=()=>[['lang','Til',[['uz','O‘zbekcha'],['ru','Русский'],['en','English']]],['theme','Fon',[['auto','Avto'],['light','Kunduzgi'],['dark','Tungi']]],['deco','Fasl bezagi',[['on','Bor'],['off','Yo‘q']]]].map(([k,t,o])=>`<p class="plab">${t}</p><div class="tabs">${o.map(x=>`<button type="button" data-act="pref" data-id="${k}" data-v="${x[0]}" aria-pressed="${PREF[k]===x[0]}">${x[1]}</button>`).join('')}</div>`).join('');

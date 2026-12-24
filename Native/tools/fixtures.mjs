// 지금 사이트에 올라간 묶음을 받아 줄인 뒤 견본 자료로 적는다. 묶음 모양이 바뀌면 다시 돌린다: node Native/tools/fixtures.mjs
import fs from 'node:fs'
const site = 'https://ecom-terminal.pages.dev/'
const out = new URL('../Core/Sources/EcomNativeCore/Fixtures/', import.meta.url)
const get = async (p) => (await fetch(site + p)).json()
const cut = (v, n) => Array.isArray(v) ? v.slice(0, n) : v
const save = (n, v) => fs.writeFileSync(new URL(n + '.json', out), JSON.stringify(v, null, 1) + '\n')
const [home, dom, glob, news, stocks, events] = await Promise.all(['bundles/home.json', 'bundles/market-domestic.json', 'bundles/market-global.json', 'bundles/news.json', 'bundles/stocks-kr.json', 'events/latest.json'].map(get))
delete home.reasons; delete home.lens; delete home.kospiChart['1y']
save('home', home)
const v = dom.views
save('market-domestic', { market: dom.market, strip: dom.strip, views: {
  amount: { ...v.amount, items: cut(v.amount.items, 5) },
  gainers: { ...v.gainers, kospi: cut(v.gainers.kospi, 5), kosdaq: cut(v.gainers.kosdaq, 5) },
  losers: { ...v.losers, kospi: cut(v.losers.kospi, 5), kosdaq: cut(v.losers.kosdaq, 5) } } })
save('market-global', { market: glob.market, strip: glob.strip, views: { indices: glob.views.indices.map((x) => ({ ...x, series: x.series.slice(-60) })) } })
save('news', { asOf: news.asOf, topics: Object.fromEntries(Object.entries(news.topics).slice(0, 5).map(([k, a]) => [k, cut(a, 3)])) })
save('stocks-kr', { ...stocks, rows: stocks.rows.filter((r) => ['005930', '000660', '005380', '035420', '035720'].includes(r[0])) })
save('events', events.filter((e) => e.level === 'alarm' || e.level === 'alert').slice(0, 12))

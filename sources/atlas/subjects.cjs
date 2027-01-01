// Each token is the name of a source plate followed by its zero-based cell.
// The short forms keep alternatives for one subject together on a line.
const plates = {
  u: 'crew',
  B: 'cabinet',
  T: 'trade',
  a: 'armour',
  w: 'wings',
  f: 'front',
  h: 'capitals',
  s: 'asia',
  p: 'plans',
  r: 'relief',
  c: 'cosmic',
  o: 'orbit',
  t: 'three',
  l: 'stellar',
  j: 'wwi',
  k: 'wwii',
  n: 'wwiii',
  m: 'machinery',
  q: 'squad',
  e: 'relics',
  v: 'spectral',
  x: 'oddities',
  b: 'wild',
  d: 'tide',
  i: 'fauna',
  y: 'myth',
  g: 'forge',
  z: 'hollow',
}
function choose(key, card, hint, r, recent = []) {
  const codes =
    key == 'mc'
      ? biome(card, hint)
      : key == 'scp'
        ? foundation(card, hint)
        : key == 'three'
          ? space(card)
          : war(key, card)
  if (!codes) throw Error('No subject for ' + card.id + ' ' + card.name)
  const pool = codes.trim().split(/\s+/)
  const fresh = pool.filter((step) => !recent.includes(step))
  const choices = fresh.length
    ? fresh
    : pool.filter((step) => recent.lastIndexOf(step) == Math.min(...pool.map((t) => recent.lastIndexOf(t))))
  const token = choices[Math.floor(r(choices.length))]
  recent.push(token)
  if (recent.length > 22) recent.shift()
  if (!plates[token[0]]) throw Error('bad token ' + token)
  return plates[token[0]] + ':' + token.slice(1)
}
module.exports = { choose }

const capitals = {
  巴黎: 'h0',
  柏林: 'h1',
  伦敦: 'h2',
  彼得格勒: 'h3',
  华盛顿: 'h4',
  王都罗马: 'h5',
  罗马: 'h5',
  维也纳: 'h6',
  君士坦丁堡: 'h7',
  勒阿弗尔: 'h8',
  尼什: 'h9',
  莫斯科: 'h10',
  华沙: 'h11',
  渥太华: 'h12',
  里约热内卢: 'h13',
  赫尔辛基: 'h14',
  布里斯班: 'h15',
  新德里: 'h16',
  哈巴罗夫斯克: 'h17',
  南京: 's30',
  东京: 's31',
  珍珠港: 's32',
}
const modern = {
  北京: 'h24',
  东京: 'h25',
  伦敦: 'h26',
  柏林: 'h27',
  新德里: 'h28',
  堪培拉: 'h29',
  巴西利亚: 'h30',
  首尔: 'h31',
  安卡拉: 'h32',
  马德里: 'h33',
  开罗: 'h34',
  比勒陀利亚: 'h35',
  斯德哥尔摩: 'n34',
}
const armies = {
  wwi: {
    fr: 'j0 f0',
    de: 'j1 f1',
    uk: 'j2 f2',
    ru: 'j3 f3',
    us: 'f4',
    it: 'j5 f5',
    at: 'f6',
    tr: 'j4 f7',
    be: 'f8',
    rs: 'f9',
  },
  wwii: {
    china: 's0 s1 f12 f13 f14',
    japan: 's6 s7 s9 f15 f16',
    us: 'k0 f17',
    uk: 'k1 f18',
    su: 'k3 f19',
    de: 'k2 f20',
    fr: 'f21',
    it: 'f22',
    pl: 'k5',
    ca: 'k0 k1',
    br: 'f17 k0',
    fi: 'k4 f23',
  },
  wwiii: {
    cn: 'f24 n0',
    jp: 'f25',
    us: 'f26 n1',
    gb: 'f29 n0',
    fr: 'f29 n0',
    de: 'f29 n0',
    in: 'n5 f26',
    au: 'f25 n1',
    ca: 'f27 n5',
    br: 'f28',
    kr: 'f24 n0',
    tr: 'n1 f26',
    es: 'f25 f26',
    eg: 'n1 f26',
    za: 'f28 n1',
    se: 'f27 n5',
  },
}
const armor = {
  china: 's12',
  japan: 's13 a17',
  us: 'k12 a14',
  uk: 'k15 a15',
  su: 'k14 a12',
  de: 'k13 a13',
  fr: 'a16',
  it: 'k16',
  pl: 'a16 k15',
  ca: 'k12 k15',
  br: 'a14',
  fi: 'k14 a12',
}
const air = {
  china: 's18',
  japan: 's20 w21',
  us: 'k24 w13 w15 w19',
  uk: 'k25 w20',
  su: 'w14',
  de: 'k26 w22',
  fr: 'k25 w13',
  it: 'k26',
  pl: 'w20',
  ca: 'w20 w13',
  br: 'k24',
  fi: 'k26',
}
// Match the roles by name, independent of how the unit columns are interleaved.
function roles(data) {
  const result = {}
  for (const row of data.trim().split('\n')) {
    const [name, ...codes] = row.trim().split(/\s+/)
    if (!codes.length || name in result) throw Error(row)
    result[name] = codes.join(' ')
  }
  return result
}
const fields = {
  wwi: roles(`
尖兵 troops
工兵 j6 f10
搜索队 j21 p22 troops
通信班 j11 p34
机枪组 j9 a8
铁丝网哨 j31 p15
步兵连 troops
卫生队 j10 a4
骑兵队 j8 j34
警戒排 p31 troops
突击队 p5 p16 troops
掷弹兵 p5 p16 troops
修桥队 f10 p21
弹药队 j35 j7 a10
战壕守军 j6 p11 p1 troops
预备旅 p28 p23 troops
运输马队 j7 a10
军列 j17 a5
前卫骑队 j34 j8
探照车 p18 j15
医疗车 a4
装甲巡车 j15 a2
筑垒队 j6 p1 f10
电台车 j16 j11
牵引车 a3 j16
侦巡车 a2 j15
骑枪队 j8 j34
救护列车 j17 a5
重型牵引队 a3 a10
指挥车 a2 j15
铁道兵团 j17 a5
铁甲列车 a5 j17
照明组 p30 p18
测距组 j21 p22
迫击炮班 j19 a9
山炮队 j18 a6
信号站 j11 p34
榴弹炮 j20 a7
速射炮 j18 a6
连发炮 a8 j9
防空炮 a11
野战炮兵 a6 j18
前沿观察所 j21 p22
压制炮群 j23 p14
要塞炮 j20 a7
铁路炮 j22
围城炮队 j22 a7
重炮阵地 j20 j23
观察气球 j26 w7
信使机 w0 w3 j25
护航机 w5 w1 j29
双翼侦察机 w2 j25 w3
前线巡逻机 w4 w11 w5
拦截机 w10 w0 j29
追击机 w1 j25 w10
三翼机 j24 w6
高空哨 w7 j26 w2
截击编队 j29 w11
轰炸飞艇 j27 w8
低空突击队 w10 w4 w1
夜航机 w8 j27 w11
远程轰炸机 w9 j28
重型轰炸机 j28 w9
联合航空队 w11 j29
`),
  wwii: roles(`
侦察班 troops k11
工兵排 k6 p21
向导队 troops p22
救护站 k8 p32 p27
野战邮局 p34 k35
通信兵 p34
前哨 troops k11
排障班 k6 p1
步兵连 troops
伞兵团 k7
海岸守军 k23 k9
突击队 troops p16
守备队 troops
反坦克组 k18 a23
机械化旅 k17 a15 tanks
预备军 p23 troops
巡逻车 k30 a19
补给车 k31 a18
抢修车 a20
侦察车 k30 k17
指挥车 a19 k30
轻装甲排 tanks a15 k17
自行火力组 a21
突击车 tanks a21
坦克连 tanks
履带车队 k17 a15
中型战车 tanks
工程战车 a20
反击群 tanks
先导战车 tanks
重装旅 tanks
装甲纵队 tanks
信号组 p34 p30
标定班 p22 k11
观察所 p22 k34
迫击炮班 k22
高射炮队 k19 a22
山炮营 k20 k18
速射炮 a22 k19
野战炮团 k20 k18
防线炮群 k23 p33
火力点 k10 p33
重炮连 k20 k23
榴弹炮队 k20
反装甲炮 k18 a23
攻城炮 k20 a21
自行炮群 a21 k21
火力司令部 k35 k34
联络机 planes k28
侦察机 planes w16
搜救机 k28 w16
试飞队 w23 planes
护航机 planes
巡逻机 planes
战斗机 planes
夜战机 planes
高空编队 w18 planes
拦截机 planes
运输机 k28 s19
俯冲机 k29 w17
前线轰炸机 w17 k29
水上机 w16
重轰编队 w18 w12 k27
远程航空队 w12 k27
`),
  wwiii: roles(`
侦搜组 n2 n3 troops
通信组 n6 a32
巡防队 troops
医疗班 n7 r32
应急队 n4 f30
工程连 n8 f30
救护组 n7 r32 n4
山地排 n5 f27
机降队 n9 f32
观察站 f31 n3
机械化营 n16 a28
联络官 n6 f35
保障队 f34 r28
救援支队 n4 n11 n28
快反营 troops n2
联合指挥部 n10 f35
巡检车 n17 a29
补给车 n23 a30
侦察车 n17 a26
无人平台 a31
装甲运输车 a26 n15
抢修车 a27 r2
卫星车 a32
步战车 n16 a28
保障车队 n23 a30
装甲先锋 n12 n13 a25
工程车 a27
重型拖车 n23 a30
主战坦克 n12 n13 n14 a24 a25
联合装甲队 n15 n16 a28 a24
快速纵队 n17 a26 r5
机动集群 n12 n14 r17
雷达班 n18 a34
测绘组 n6 r22
前沿观察所 n3 f31
预警车 a34 n18
气象站 r34 n33
防空车 n21 a35
自动炮 n16 a28
自行榴弹炮 n19 a33
火力营 n19 n20 a33
岸防炮队 n20 a35
拦截阵地 n21 r33
火箭炮团 n20 a35
防空旅 n21 r33
雷达网 n18 a34
重炮群 n19 a33
火力中心 n10 r9
侦察无人机 n26 w35 r22
通信中继机 w31 n33
轻型直升机 n28 n27
搜救直升机 w32 n28
护航机 n24 w26
空中加油机 w29
预警机 w31
巡逻机 w27 n25 w26
截击机 n24 w25
隐身战机 w24 n25
无人机群 w34 n22
攻击直升机 n27
多用途战机 w25 w27 n24
战略运输机 w30 n29 w33
远程轰炸机 w28
航空集群 w26 w25
`),
}

const special = roles(`
马恩出租车队 f11
东线穿插营 f1 j1
蒙斯徐进炮组 j23
彼得格勒后备队 f3 j3
圣米耶勒桥梁队 f10
伊松佐山地救护队 j10
双城联络组 j11
海峡守备旅 j4
伊瑟河闸门队 p25
塞尔山预备团 f9
淞沪守城营 f12
横须贺海航整备队 s11
诺曼底滩头工兵 k9
敦刻尔克撤收队 s28
伏尔加渡河队 p21
东普鲁士调度班 k35
马奇诺掩体组 h23
山麓炮兵联络队 p34
但泽接应站 k5
迪耶普登陆队 k9
纳塔尔航线地勤 w23
卡累利阿滑雪队 f23
渤海联合保障队 f34
北海道海上巡护队 f33
加州快速空运队 w30
海峡交通管制组 n10
塞纳轮值小队 f29
巴伐利亚工程营 f30
高原救护分队 n7
达尔文海上搜救队 n11
极地通信站 r34
亚马孙河巡逻队 f33
仁川空情中心 n10
海峡联合哨所 f31
伊比利亚护航队 n31
苏伊士护航站 n30
好望角远行队 n23
北境分散哨 f27
`)
function match(n, rules) {
  for (const [pattern, codes] of rules) if (pattern.test(n)) return codes
}
const historic = [
  [/航母|航空舰队|埃塞克斯|企业号|光辉号|舰载机|水机母舰|着舰/, 's24'],
  [/海军设营|港湾防护|港口探照/, 'h22'],
  [/东京快车|潜艇输送|潜航截运|级潜艇/, 's29'],
  [/舰炮齐射/, 's25'],
  [/舰炮|战列舰|澳大利亚号|威尔士亲王号|岸防舰/, 'k33'],
  [/驱逐|巡洋|哨舰|炮舰|舰艇|舰队对空|利安德号|皮凯号|鲁伊特号/, 'k32'],
  [/护航|船队|航行补给|鱼雷艇/, 's26'],
  [/喷火战斗机|喷火 Mk|飓风/, 'w20 k25'],
  [/P-38/, 'w15'],
  [/F4U|海盗中队/, 'w19'],
  [/水上机|水侦|卡塔利娜|水上巡逻/, 'w16'],
  [/双翼机/, 'w3'],
  [/运输机|空运/, 's19 k28'],
  [/M4A2|谢尔曼/, 'k12 a14'],
  [/斯图亚特|玛蒂尔达/, 'k15'],
  [/履带/, 'k17 a15'],
  [/担架|卫生员/, 'k8'],
  [/工兵|工程营/, 'k6'],
  [/迫击炮/, 'k22'],
  [/防空/, 'k19'],
  [/要塞炮|岸炮/, 'k23'],
  [/装甲列车/, 's34'],
  [/自行火炮/, 'a21'],
  [/山地电讯|电讯组/, 'p34'],
  [/渡河|便桥|贝利桥/, 'p21'],
  [/象队/, 'b28'],
  [/骡马/, 'j7'],
  [/战车纵队/, 's13'],
  [/丛林侦察|竹林/, 'f15'],
  [/大刀|白刃/, 's3'],
  [/长城/, 's33'],
  [/飞虎|陈纳德/, 's18'],
  [/东北抗|雪地|冰天/, 's2'],
  [/B-29/, 's22'],
  [/B-24/, 'w12 k27'],
  [/零式|零战|九七式战斗/, 'w21 s20'],
  [/俯冲|九九式舰/, 's23'],
  [/陆攻|舰攻|鱼雷机|轰炸机/, 's21'],
  [/空母|航母|航空母舰|赤城|加贺|飞龙|苍龙/, 's24'],
  [/大和|武藏|长门|战列|舰队决战/, 's25'],
  [/潜艇|潜水艇|潜航/, 's29'],
  [/巡洋|驱逐舰|水雷|护航舰/, 'k32'],
  [/山本五十六|海军军官/, 's10'],
  [/登陆|登陆艇/, 's28'],
  [/海军陆战|海岸步兵/, 's27'],
  [/淞沪|四行仓库/, 'f12'],
  [/珍珠港/, 's32'],
  [/东京/, 's31'],
  [/南京/, 's30'],
  [/KV|T-?34|IS-2/, 'k14 a12'],
  [/豹式|四号坦克/, 'k13 a13'],
  [/PK36|PAK|反坦克/, 's14'],
  [/卡秋莎/, 'k21'],
  [/山炮|步兵炮|野炮/, 's8'],
  [/决堤|黄河|洪水/, 'p25'],
  [/机枪/, 'k10'],
  [/铁道|铁路/, 's34'],
  [/榴弹炮/, 'k20'],
  [/骑兵/, 's17'],
  [/碧蓝航线|护航|运输船|船团/, 's26'],
  [/地道|最后防线|守备|堡垒/, 's15'],
  [/卡车|滇缅|补给线|运输队/, 's16'],
  [/海航|飞行员/, 's11'],
  [/抗联|游击|民兵/, 's0 f13'],
  [/军校|红军|教导队/, 'f14'],
  [/通信|电台|广播|军情|情报/, 's5'],
  [/生产|秋收|苏区/, 's35'],
  [/万里|山河/, 's33'],
  [/蒋介石|毛泽东|周恩来|卫立煌|张自忠|汪精卫|督战|干部/, 's4'],
  [/总动员|同盟|合作|同胞|团结|万岁|联合|统一战线|共荣/, 'p28 k35'],
  [/医疗|医护|救护/, 'k8'],
  [/竹林/, 'f15'],
  [/军刀|武士/, 's9'],
  [/开发|研发|研究/, 'p35'],
  [/反制|伏击|埋伏|地雷战/, 'p31'],
  [/炮击|开炮|轰炸|火力|精确/, 'p14 p24'],
  [/警报|信号/, 'p30'],
  [/救援|增援|补给/, 'p20 p0'],
  [/反攻|攻击|突击/, 'p17 p5'],
]
// Distinct viewpoints for two printings of each tactical order.
const alternatives = {
  wwi: 'j35 j6 a3 h19 p23 j8 a3 p31 j32 j33 j32 a8 j11 j16 j23 j31 p31 j34 j27 j31 j7 f10 j21 h20 j32 p14 j31 h18 h20 p13'.split(
    ' ',
  ),
  wwii: 'p20 s15 a20 h23 p23 k17 a20 k11 p14 k35 p24 k10 p34 p29 k20 p26 p31 k9 p10 k32 k31 p1 k11 p28 p14 p24 p15 h21 k35 p13'.split(
    ' ',
  ),
  wwiii:
    'f34 f30 a27 r27 r23 n17 a31 n2 r10 n10 r24 r16 r34 r29 n19 r26 r31 r5 r8 n31 w33 n8 f31 r9 r14 n11 r15 r28 f34 r8'.split(
      ' ',
    ),
}
const reaction = [30, 31, 32, 33, 16, 26, 17, 14, 34, 22, 23, 27, 10, 2]
function war(key, c) {
  const n = c.name,
    side = c.id.split('.')[1],
    modernDay = key == 'wwiii'
  const unit = n.split('·').at(-1)
  if (c.kind == 'headquarters') return (modernDay && modern[n]) || capitals[n]
  if (special[n]) return special[n]
  if (!c.id.startsWith(key + '.')) {
    const japan = c.faction == 'japan'
    const historicSide = {
      aif: 'uk',
      seac: 'uk',
      pacific: 'us',
      fareast: 'su',
      nzforce: 'uk',
      knil: 'uk',
      indochina: 'fr',
      levant: 'uk',
    }[c.faction]
    if (historicSide) {
      const regional = {
        infantry: armies.wwii[historicSide],
        tank: armor[historicSide],
        fighter: air[historicSide],
        bomber: 'w12 w17 k27',
        artillery: 'k18 k20',
      }[c.kind]
      const result = match(n, historic) || regional
      if (result) return result
    }
    return (
      match(n, historic) ||
      {
        tank: japan ? 's13 a17' : 's12',
        artillery: japan ? 's8' : 's14 k20',
        fighter: japan ? 's20 w21' : 's18 k24',
        bomber: japan ? 's23 s21' : 's22 k27',
        infantry: japan ? 's6 s7 s9 f16' : 's0 s1 f13 f14',
        order: 'j33 p9 p23 p28 k35 p4 p22 p30 p7',
        counter: 'p31 p30 p16 p33',
      }[c.kind]
    )
  }
  const o = c.id.match(/\.o(\d+)$/),
    r = c.id.match(/\.r(\d+)$/)
  const ops = modernDay ? 'r' : 'p'
  if (o) {
    const i = Math.floor((Number(o[1]) - 1) / 2)
    if (modernDay) {
      if (i == 7 && Number(o[1]) % 2 == 0) return 'n35'
      if (i == 19 && Number(o[1]) % 2 == 0)
        return { jp: 'n32', us: 'n30', gb: 'n31', cn: 'n30', fr: 'n32' }[side] || 'n31'
    }
    return Number(o[1]) % 2 ? ops + i : alternatives[key][i]
  }
  if (r) {
    const i = Math.floor((Number(r[1]) - 1) / 2)
    if (Number(r[1]) % 2) return ops + reaction[i]
    if (modernDay)
      return ['r30', 'n3', 'n7', 'r33', 'n2', 'r15', 'n12', 'a33', 'a32', 'f31', 'r4', 'n8', 'n20', 'f30'][i]
    return (
      key == 'wwi'
        ? ['p18', 'j21', 'j10', 'a6', 'j9', 'j31', 'p11', 'j23', 'j11', 'p7', 'p4', 'p21', 'j32', 'a3']
        : ['p18', 'k11', 'k8', 'k18', 'k10', 'p15', 'p11', 'k20', 'a19', 'p7', 'p4', 'k6', 'k21', 'a20']
    )[i]
  }
  if (/\.study[12]$/.test(c.id))
    return modernDay ? 'r35 r6' : c.id.endsWith('1') ? 'p35' : key == 'wwi' ? 'j33' : 'k35'
  if (unit == '先遣纵队') return { wwi: 'w11', wwii: air[side], wwiii: 'w26' }[key]
  if (unit == '机动要塞')
    return {
      wwi: { de: 'j14', fr: 'j13', uk: 'j12', us: 'a1', ru: 'a0' }[side] || 'a0 a1 j12 j13',
      wwii: armor[side],
      wwiii: 'n12 a24 a25',
    }[key]
  if (unit == '战地整编') return modernDay ? 'r9' : key == 'wwi' ? 'j30' : 'p9'
  if (unit == '全线反攻') return modernDay ? 'r17 n14' : 'p17 p14'
  if (unit == '近卫营' || unit == '海陆旅') return armies[key][side]
  const overrides =
    side == 'china'
      ? {
          侦察班: 's0',
          通信兵: 's5',
          反坦克组: 's14',
          补给车: 's16',
          山炮营: 's14',
          运输机: 's19',
          重轰编队: 's22',
        }
      : side == 'japan'
        ? {
            侦察班: 's6 f15',
            山炮营: 's8',
            海岸守军: 's27',
            俯冲机: 's23',
            前线轰炸机: 's21',
            重轰编队: 's21',
            远程航空队: 's21',
          }
        : {}
  const code = overrides[unit] || fields[key][unit]
  return code?.replace('troops', armies[key][side]).replace('tanks', armor[side]).replace('planes', air[side])
}

const worlds = {
  cosmos: 't0 t1 t2 t3 t5 c2 o0 o1 o2 o3',
  dark: 't4 c6 c7 c8 c9 c10 o4 o5 o6',
  death: 't6 c12 c13 c14 c15 c16 c17 o7 o8 o9 o10 o11',
  wander: 't7 t8 c18 c19 c20 o12 o13 o14 o15',
  ball: 't9 c24 c25 c28 o16 o17',
  sun: 't10 c26 c27 l28 l30 o18 o19',
  nova: 't11 c0 c22 c23 o20 o21',
  teacher: 't12 l2 o22 o23',
  eyes: 't13 l9 o24 o25',
  cannon: 't14 l24 o25 o26',
  poem: 't15 c33 o27 o28 o29',
  micro: 't16 c4 u17 o30 o31',
  morning: 't17 l27 l11 o32 o33',
  silence: 'c29 l34 l35 o34 o35',
}
const centres = {
  cosmos: 't0',
  dark: 't5',
  death: 'c17',
  wander: 't7',
  ball: 'c25',
  sun: 't10',
  nova: 't35',
  teacher: 'o22',
  eyes: 't13',
  cannon: 'o26',
  poem: 't15',
  micro: 'o30',
  morning: 'o33',
  silence: 'o34',
}
const chapters = roles(`
红岸监听站 o2
黑暗森林广播站 c9
二维跌落边界 c12
行星发动机组 o12
宏电子云团 c24
轨道反射镜组 o19
星光城交接班 u15
山村课堂 o22
地层感知小组 l9
地心隧道列车 t14
诗云演算核心 o27
微城培育舱 t16
真理祭坛 o33
日冕干扰阵列 l34
测绘员 u0 l3
传信者 u1 l1 t19
护理组 u2 l6
研究员 t20 u3 l11
勘探者 l3 u4 t22 l9
导航员 u5 l10
维护队 u6 c27 t21
记录员 u7 l5
译码组 u8 l16 t19
冬眠者 l8 u9
先遣队 t18 u10
观测哨 u11 l4 l0
远征队 u12 u10 t18
驻守者 u13 t23
决策组 u14 t23
文明议会 u15 l7
探测球 l13 t2
工程车 l25 t30
运输舱 u21 t29
中继车 u20 l25
勘探艇 t24 t29
小型站 l29 c23
轨道舱 c11 u21
采矿船 t31 l24
自律工厂 u22 l20
先遣舰 l17 c6
重型机甲 u18 l24
发动机 t7 o14
远征母舰 l22 c31
迁徙船坞 u23 l20
城市舰 l19 t35
行星堡垒 t28 c32
探针 t2 t3 l13
信号台 l31 t0
观测站 t32 c1
干涉仪 l32 t5
辐射源 l35 c0
阵列天线 t5 l31
反射镜 l28 t10
预警塔 t34 c11
辐射阵列 l30 c26
共振器 c28 t9
加速环 l27 o32 t17
轨道阵地 l18 t33
聚焦塔 l28 c26
能量矩阵 l34 c4
引力阵列 c3 o3
恒星引擎 l35 t7
微型飞行器 l12 l13
传输艇 l14 t27
中继卫星 l12 t32
探索船 t24 c6 l15
护卫机 l17 c30
高空舱 u21 l10
穿梭机 t29 l14
追踪者 l16 t24
轨道护卫舰 t25 l17
星际航船 l22 c6
信号舰 l15 t27
投送艇 t27 l14
深空巡航舰 l21 t25
远航方舟 l18 t28
星系舰队 u32 l23 t26
巡天者 l16 l32
观测母舰 c31 l22
相位重启 o10 c15
轨道壁垒 c32 t28
星云坍缩 u31 c8
能量补给 u24
加固 u22
自我修复 u26 c21
偏转护罩 u25 c32
换防 u19 u23
紧急机动 u33
重构 l33
暗面飞行 c6 o6
反物质 u31
重新编组 u32
定向辐射 u30 c9
引力井 c8 o6
切断联络 l34
驱逐 t25 c35
突围 u29
阻滞 c32
侧击 c30
破阵 c34
瓦解 c12 o8
封锁 c31
深空数据 o29 u35
扩建 l20
警戒 c5
轨道变换 u33 c14
辐射风暴 u27 o35
扫荡 c34
封路 u28
备战 u14
集结 t26
空间跌落 u34 o9
外星信号 c9 t5
伏线 o3
冷冻复苏 l8 u9
光学迷彩 l33
超弦回声 c3 u34
路障 c32
坐标偏转 o9
拦阻 c30
信号中断 l34
暗哨 c5
事件视界 c8 o6
备用通道 c15
回击 u30
抢修预案 c27
前沿开发 t20 u3
战略开发 l7 u14
`)
function space(c) {
  const series = c.faction.slice(6)
  if (c.kind == 'headquarters') return centres[series]
  const [setting, role] = c.name.split('·')
  if (!role) return chapters[setting]
  if (
    series == 'cosmos' &&
    setting == '红岸' &&
    c.kind == 'infantry' &&
    /观测|研究|译码|传信|记录/.test(role)
  )
    return 'l0 t19 u16 l1'
  if (series == 'teacher' && c.kind == 'infantry' && /记录|研究|传信|驻守/.test(role)) return 'l2 o22 t12'
  if (series == 'wander' && c.kind == 'tank' && /勘探|工程|发动机|运输|中继/.test(role))
    return 'l26 c19 t30 o14'
  if (series == 'cannon' && c.kind == 'artillery' && /聚焦|共振|能量/.test(role)) return 't33 o26'
  if (series == 'poem' && /城市舰|小型站/.test(role)) return 'o28 l19'
  if (series == 'micro' && /研究员|记录员/.test(role)) return 'u17'
  if (series == 'ball' && /研究员|记录员/.test(role)) return 'c25 l11'
  // The second print of a tactic illustrates the setting of its story.
  if (/\.[or]\d+[02468]$/.test(c.id) && !/自我修复|护罩|引力井|事件视界|复苏|定向辐射/.test(role)) {
    const location = match(setting, [
      [/三日/, 't1 o0 c2'],
      [/红岸/, 't0 o2'],
      [/引力波/, 'o3 t5'],
      [/雪地/, 'o4'],
      [/黑域/, 'o6'],
      [/地下城/, 'o5 c10'],
      [/曲率/, 'c14 o9'],
      [/光粒/, 'o7 c13'],
      [/四维/, 'o10 c15'],
      [/小宇宙/, 'o11 c16'],
      [/木星/, 't8 o13 c20'],
      [/冰原|极夜/, 'o15 o21'],
      [/太阳系/, 'o8'],
      [/课堂/, 'o22'],
      [/花海|草原/, 'o24'],
      [/地心|地幔|地核/, 'o25 o26'],
      [/奇点/, 'c8'],
    ])
    return location || worlds[series]
  }
  return chapters[role]
}

// Species take precedence over unit roles, including all four growth stages.
// Group close relatives if the painting depicts the same body form.
const species = new Map()
function habitat(prefix, table) {
  const cells = table.trim().split(/\s*[|]\s*|\n\s*/)
  if (cells.length != 36) throw Error(prefix + ' habitat ' + cells.length)
  for (const [i, labels] of cells.entries())
    for (const name of labels.split(' ')) {
      if (name == '-') continue
      if (species.has(name)) throw Error('ambiguous species ' + name)
      species.set(name, prefix + i)
    }
}
habitat(
  'b',
  `
狼 恶狼 迷雾狼 寒冬狼|狐狸|北极熊|兔子 森林兔|熊猫|豹猫
猫|马|驴 骡|牛|羊 谜题羊|猪
骆驼|羊驼|山羊|犰狳|野鹿|野猪
大角羊|暮色松鼠|灰熊 悬熊|瞪羚|鳄鱼 凯门鳄|大猩猩
科莫多巨蜥|卷尾猴|驼鹿|浣熊|大象|雪豹
袋鼠|老虎|鬃狼|森蚺|野牛|犀牛
`,
)
habitat(
  'i',
  `
蜜蜂|蝙蝠|鹦鹉|鸡|渡鸦 乌鸦|企鹅
走鹃|蜂鸟|曦鹤|鲸头鹳|白头海雕|鸸鹋
海鸥|巨嘴鸟|林鸱|冠蓝鸦 小鸟|丝蛾|末地蜻蜓
巨钳甲虫 黏液甲虫|喷火甲虫|蚊群 绯红蚊子 诡异蚊鬼|月光蠕虫 塔木蛀虫|蜘蛛|洞穴蜈蚣
苍蝇|响尾蛇|蟑螂|切叶蚁 恐蚁劳工|沙漠蛛蜂|香蕉蛞蝓
岩磙兽|食蚁兽|狮尾狒狒|袋獾|蜜袋鼯|臭鼬
`,
)
habitat(
  'd',
  `
美西螈|鱿鱼 大王乌贼|发光鱿鱼|海豚|海龟 水龟 星壳龟|河豚
鳕鱼 大西洋鳕鱼 绿鳕 宇宙鳕鱼|鲑鱼 粉鲑|热带鱼 末地鱼 蓝鳃太阳鱼|蝌蚪 跨座蝌蚪|水母 栉水母 箱水母|海马
虎鲸|锤头鲨|龙虾|水滴鱼|海豹|大鳄龟
螳螂虾|鸭嘴兽|抹香鲸|皱鳃鲨|拟态章鱼|宙游鲟 雀鳝
鲶鱼 鲿鱼 反游猫鱼|飞鱼|骷髅剑鱼|青蛙 雨蛙|弹涂鱼|鲎虫
太平洋比目鱼 大西洋比目鱼|虹鳟鱼 褐鲑鱼|黑鱼 黑鲈鱼 河鲈鱼 尼罗河鲈鱼|鲤鱼 尼罗罗非鱼 大盖巨脂鲤|北美狗鱼 巨滑舌鱼|食人鱼
`,
)
habitat(
  'y',
  `
火龙|冰龙|电龙|海蟒|翼蚺|九头蛇
末影龙|娜迦|死亡蠕虫|炽岩|烈焰人|疣猪兽 僵尸疣猪兽
快乐恶魂 小恶魂 恶魂|灵魂鹫|诡异蟾蜍 跨座兽|骨蟒|潜影贝|虚空蠕虫
骷髅 流浪者 沼骸 凋灵骷髅|僵尸 尸壳 溺尸 僵尸村民 忠诚的僵尸 悚怖食尸鬼 巫妖仆从|猪灵 猪灵蛮兵 僵尸猪灵|末影人 阴影行者 幽灵 轻语灵 瞻远者|骷髅马 骷髅马骑手 悚怖尸骑|冰雪守卫 寒霜潜伏者
骏鹰|鸡蛇|小精灵 悦灵 花飘飘|铜羽泽鹗|独眼巨人 武装巨人|食人妖 洞穴巨魔
蛇发女妖|塞壬|恐蚁女皇 恐蚁军士|洞穴蜘蛛|牛头人 米诺菇|冰精灵 破碎冰精灵
`,
)
habitat(
  'z',
  `
哞菇 棕色哞菇|嗅探兽|劫掠兽|旋风人 沙风怪|鸡骑士|蜘蛛骑士
獠牙兽 悚怖尸兽|末影缓步兽 海熊|末影噬菌体|灵翼 幻翼|跳鼠|蘑菇兔
炽足兽|砷铅铁傀儡 高塔守卫|狗头人|蠹虫 末影螨|雪傀儡|僵尸马
掠夺者|卫道士|唤魔者|铁傀儡|末地史莱姆 迷宫史莱姆 Slime|守卫者 魔鳉
-|-|-|-|-|-
-|-|-|-|-|冰雪女皇
`,
)
Object.entries({
  雪怪: 'g28',
  流浪商人: 'g5',
  复刻怪: 'g29',
  漫游立方: 'g29',
  冰晶: 'g12',
  岩浆怪: 'g9',
  砷铅铁恶灵: 'y12',
  哥布林骑士: 'g24',
  链锤哥布林: 'g24',
  红帽地精: 'g25',
  红帽工兵: 'g25',
  巨人矿工: 'g3',
  地底矿工: 'g3',
  骷髅德鲁伊: 'g26',
  悚怖尸巫: 'g26',
  幻影骑士: 'g27',
  大西洋鲱鱼: 'd7',
  鲦鱼: 'd7',
}).forEach(([name, code]) => species.set(name, code))
const crafts = {
  pulse: 'T0 T1 T2 T3 T4 g6 g7 g8',
  bell: 'g0 g1 g5 z24 g35',
  dig: 'z28 z29 T6 T7 T8',
  reef: 'T9 T10 T11 g34 z30',
  gold: 'T12 T13 T14 T15 g32',
  rift: 'T16 T17 g33 g30',
  echo: 'T18 T19 T20',
  vault: 'T21 T22 T23 g23',
  brew: 'T24 T25 g17 g4 z34',
  frost: 'T26 T27 T28 T29',
  rail: 'T30 T31 T32 g11',
  rune: 'T33 T34 T35 g16',
}
const workshop = [
  [/HOME/, 'g0'],
  [/村民|农田|赶集/, 'g1 g35'],
  [/铁匠|铸造|铁砧|匠魂/, 'g2 T35'],
  [/信标/, 'g10'],
  [/闪电苦|爬行者/, 'g22'],
  [/Slime/, 'z22'],
  [/小白|流浪者/, 'y18'],
  [/雪怪/, 'g28'],
  [/亡灵法师|凋零|凋灵/, 'g26'],
  [/牛头人/, 'y34'],
  [/女巫/, 'g4'],
  [/猪灵/, 'y20'],
  [/骷髅骑士/, 'y22'],
  [/恶魂/, 'y12'],
  [/守卫者/, 'z23'],
  [/卫道士/, 'z19'],
  [/监守者/, 'T18'],
  [/恼鬼|幻翼/, 'z9'],
  [/末影水晶/, 'g12'],
  [/末影珍珠/, 'g20'],
  [/龙蛋/, 'g21'],
  [/龙息|屠龙/, 'y0'],
  [/末影龙|终末之战/, 'y6'],
  [/红石大爆炸|炸药|爆裂|大炮|TNT/, 'g22'],
  [/盾牌|防爆/, 'g14'],
  [/不死图腾/, 'g19'],
  [/金苹果|金胡萝卜/, 'g18'],
  [/鞘翅|飞行队|滑翔|轰炸艇/, 'T5'],
  [/附魔|书页|书库|抄经|书架/, 'T34 g16'],
  [/命令方块|Error|NBT|VAPE|封禁|创造模式/, 'g29'],
  [/暮色森林/, 'g31'],
  [/残骸|铜甲|铁甲/, 'g15'],
  [/远程折跃|放逐之门/, 'g30'],
  [/等价交换|宝库|供给箱|补给箱|末影箱/, 'g23'],
  [/地窖|矿洞|探矿|挖掘|矿工/, 'g3 T19'],
  [/牛奶/, 'B19'],
  [/饥饿|面包|甜莓/, 'z25'],
  [/铁机|机械动力|飞轮/, 'g7 g6'],
  [/侦测|红石|短路|电路|充能|供电|信号/, 'g8 T2'],
  [/活塞|齿轮|生产线/, 'g7'],
  [/火把|铜灯|萤石|蜡烛/, 'g9 T0'],
  [/开关|拉杆|闭锁|断路/, 'T1'],
  [/投掷|塔台|发射|火力/, 'T4'],
  [/铜线|技师|工匠/, 'T3'],
  [/铁路|道岔|铁轨|铺轨/, 'T31'],
  [/矿车/, 'g11 T32'],
  [/列车|机车|隧道|快车/, 'T30'],
  [/村庄|村口|驻村|烦村/, 'g0 g35'],
  [/钟/, 'z24'],
  [/青金石磨粉/, 'z32'],
  [/绿宝石|翠玉/, 'z26'],
  [/商|皮匠|行脚/, 'g5'],
  [/牧犬|猎犬/, 'b0'],
  [/珊瑚|鱼群/, 'd8'],
  [/三叉戟|沉城/, 'T10'],
  [/船坞|失事|沉船/, 'z30'],
  [/贝壳|海晶|海洋|潜水/, 'T9'],
  [/潜艇|鹦鹉螺/, 'T11'],
  [/渔网/, 'z27'],
  [/陶|纹样/, 'T7 z28'],
  [/遗构|古迹|挖掘/, 'z29'],
  [/沙子|砂纸|发掘/, 'T6'],
  [/黑石|地狱|熔岩|熔炉|岩浆/, 'g32 T15 z33'],
  [/金锭|镀金|碎金|铸币/, 'T12'],
  [/浮空|舰|方舟|穿梭机/, 'T17'],
  [/紫颂/, 'T16'],
  [/羊毛/, 'b10'],
  [/幽匿|古城|暗岩/, 'T18'],
  [/声波|回声|回音|震荡/, 'T20'],
  [/试炼|铜门|密室/, 'T21'],
  [/弩|毒箭|飞箭/, 'T22'],
  [/重锤|斗士/, 'T23'],
  [/风弹|风爆|一阵风/, 'z3'],
  [/药液|长饮|药剂|瓶|毒|药水/, 'g17 z34'],
  [/雪橇|驮队/, 'T28'],
  [/岩羊/, 'b14'],
  [/冰桥|封冻|冰道/, 'T29'],
  [/铁桥|吊桥/, 'z31'],
  [/锋利|横扫|剑/, 'T35 g13'],
  [/青金石/, 'g12 T33'],
  [/配方|开发/, 'g16'],
]
function biome(c) {
  const n = c.name.split('·')[0].trim(),
    code = species.get(n)
  if (c.id.startsWith('fauna.')) return code
  return (
    code ||
    match(n, workshop) ||
    crafts[c.id.split('.')[1]] ||
    {
      counter: 'g14 T22 g13',
      order: 'g16 g20 g13 z31',
      infantry: 'g1 g2 g3',
      artillery: 'T4',
      fighter: 'T5',
      bomber: 'T5',
      tank: 'z21',
    }[c.kind]
  )
}

// Named artifacts and well-defined projects override loose keyword matches.
// Each entry is an illustration for this adaptation, not a canonical likeness.
const anomalies = {
  1137: 'x1',
  1300: 'q22',
  1376: 'e20',
  2258: 'x20',
  2280: 'x25',
  2732: 'e23',
  2440: 'B26',
  2456: 'm28',
  268: 'x31',
  3715: 'B21',
  3990: 'v16',
  513: 'x5',
  '001': 'x28',
  '002': 'v4',
  '003': 'e2',
  '004': 'e1',
  '005': 'e0',
  '006': 'e3',
  '008': 'e4',
  '009': 'e5',
  '010': 'e34',
  '012': 'e13',
  '013': 'x4',
  '015': 'm14',
  '016': 'v29',
  '018': 'e29',
  '019': 'e21',
  '020': 'v24',
  '021': 'v28',
  '023': 'v19',
  '024': 'e16',
  '025': 'B24',
  '028': 'e12',
  '031': 'e22',
  '033': 'e13',
  '034': 'e33',
  '035': 'e22',
  '037': 'c0',
  '038': 'x18',
  '042': 'y24',
  '043': 'e19',
  '044': 'k20',
  '045': 'm23',
  '046': 'v25',
  '047': 'e4',
  '049': 'x6',
  '052': 'm8',
  '053': 'e27',
  '058': 'v27',
  '059': 'v32',
  '061': 'B5',
  '062': 'e15',
  '064': 'v8',
  '065': 'v24',
  '066': 'e28',
  '067': 'x2',
  '072': 'B14',
  '073': 'v14',
  '074': 'i26',
  '076': 'x7',
  '078': 'v17',
  '079': 'e15',
  '080': 'v13',
  '081': 'x23',
  '083': 'x19',
  '084': 'v6',
  '087': 'v0',
  '093': 'e32',
  '096': 'x8',
  105: 'x9',
  106: 'x10',
  131: 'v34',
  166: 'x11',
  173: 'x12',
  178: 'B29',
  200: 'm7',
  217: 'm2',
  227: 'm23',
  261: 'x13',
  294: 'e25',
  310: 'v12',
  409: 'v32',
  429: 'm9',
  457: 'x23',
  500: 'B13',
  504: 'B20',
  682: 'x15',
  803: 'm2',
  808: 'e9',
  816: 'm0',
  914: 'e9',
  939: 'v19',
  999: 'x16',
  1182: 'e6',
  1248: 'e17',
  1250: 'B9',
  1762: 'e26',
  2000: 'm14',
  2435: 'v34',
  2731: 'v15',
  3000: 'v28',
  3999: 'm16',
  4231: 'x19',
  4715: 'v17',
  '05': 'x21',
}
const teams = [
  [/Gamma-6|海之戟|水下|湖泊|海洋|深渊|河口|更大的船|潜水/, 'q7'],
  [/Zeta-9|鼹鼠|悬崖|探险|矿井|地底|地下/, 'q6'],
  [/Beta-7|瘟疫|防疫|药监|害虫|清洁工|清洗|化学/, 'q2'],
  [/Epsilon-9|噬火者|付之一炬|灼烧器|熔炉|森林之火/, 'q10'],
  [/Tau-5|轮回|阿西莫夫|外骨骼|最后的希望|重装|十六吨/, 'q11'],
  [/Alpha-1|红右手/, 'q0'],
  [/Nu-7|落锤|滚雷/, 'q15'],
  [/Epsilon-11|九尾狐/, 'q1'],
  [/冬季|风雪/, 'q4'],
  [/Epsilon-6|森林|乡里|牡鹿|园丁|动物|落叶|月光花/, 'q5'],
  [/猎人轰炸|女武神|Sigma-9/, 'q17'],
  [/啸鹰|飞行|长生鸟/, 'q16'],
  [/天网|调试|技术支持|虚数|玩家/, 'q8 q9'],
  [/情报|信标|红鲱鱼|监控|非礼勿/, 'q9 q29'],
  [/行星仪|观鸟|夜鹭|蝴蝶/, 'q8 q5'],
  [/联邦探员|城市|街头|警察|律法|评论家|抢劫/, 'q12 m20'],
  [/书|教授|教职|终身/, 'q33 q18'],
  [/护送|快递|媒介|锁肉|最高出价|盒|包在我身上/, 'q3 q30'],
  [/急救|善后|糖丸/, 'q13'],
  [/终点站|车|福特/, 'q14'],
  [/守护|守卫|驻军/, 'q21 q35'],
  [/时间|旅人|心胜|无垠|捉鬼|女巫|神|须臾/, 'q35 m19'],
]
const objects = [
  [/摄影机/, 'e20'],
  [/帽机|棒球帽|窃取帽/, 'x31'],
  [/牛铃/, 'x5'],
  [/传心茶壶|K.O.茶/, 'B21'],
  [/售货|贩卖机/, 'e24'],
  [/球体/, 'v30 e29'],
  [/眼蛛/, 'y33'],
  [/完美|永生/, 'x1 e3'],
  [/玫瑰/, 'v26'],
  [/日落|夕阳/, 'v10'],
  [/鲜血|血液/, 'B12'],
  [/血月|月球|月亮|月面|日食/, 'v10 x34'],
  [/黑洞|星球|星系|行星|星空|外太空|extraterrestrial/, 'v11 x34 v30'],
  [/录音|唱片|黑胶|留声/, 'e19 e17'],
  [/钢琴/, 'B3'],
  [/琴弦|提琴/, 'B0'],
  [/喇叭|号角/, 'B1'],
  [/音乐盒|八音盒/, 'B2'],
  [/耳机/, 'B5'],
  [/收音|无线电|广播|电台|话筒/, 'B4'],
  [/录像|磁带|录像带|光碟|VHS/, 'B8 e17'],
  [/摄像|相机|照相机/, 'e20 q32'],
  [/摄影|照片|相片|相册|合影/, 'e14 B11'],
  [/电视|频道|电视剧|节目/, 'e16'],
  [/电影|影院|放映|剧院/, 'B6'],
  [/游戏|电玩/, 'B7'],
  [/电话|手机|通讯|呼叫/, 'e18'],
  [/网络|网站|软件|系统|电子邮件|计算机|电脑|代码|computer/, 'B9 e15 B10'],
  [/火车|铁道|轨道|列车|地铁/, 'm8'],
  [/轮船|海盗|沉船|船|游艇|潜艇/, 'x32 m11'],
  [/卡车|货车|大巴|公交/, 'q14'],
  [/飞行器|客机|飞机|航班/, 'm10'],
  [/汽车|轿车|赛车|出租车|公路|马路|vehicle/, 'm9 v5'],
  [/沙漏/, 'e8'],
  [/钟|闹铃/, 'e6'],
  [/手表|怀表|秒表/, 'e7'],
  [/日历|时间|时刻|时光|永恒|循环|过去|倒计时|时空/, 'e6 e7 e8 v0'],
  [/镜子|镜面|镜中|镜像|倒影/, 'v33 m16'],
  [/眼镜|墨镜/, 'B29'],
  [/眼睛|凝视|眼球|注视|双眼/, 'v34'],
  [/钥匙/, 'e0'],
  [/锁|铁门/, 'x0 e1'],
  [/门框|门户|入口|传送门|大门|门扉|门后/, 'v1 v9'],
  [/面具/, 'e22'],
  [/雕像|雕塑|石像|塑像/, 'x12 x30 v14'],
  [/玩偶|玩具娃娃|人偶|木偶|布偶/, 'e27'],
  [/泰迪|毛绒|小熊/, 'e28'],
  [/木箱|盒子|箱子|宝箱/, 'e26'],
  [/魔方|立方|方块/, 'e31'],
  [/宝石|水晶|晶体|矿石|钻石/, 'v32'],
  [/护符|项链|项圈|坠饰|项坠/, 'e34 x35'],
  [/戒指|指环/, 'e11'],
  [/指南针|罗盘/, 'e35'],
  [/硬币|钱币|金币|钞票|货币/, 'e32 m34'],
  [/王冠|皇冠/, 'e23'],
  [/王座|椅/, 'm18 x24'],
  [/帽子|礼帽/, 'x31'],
  [/大衣|外套|服装|衬衫/, 'B24'],
  [/鞋|靴/, 'B28'],
  [/手枪|枪械|步枪|子弹/, 'B25'],
  [/匕首|刀|利刃/, 'e33'],
  [/宝剑|长剑|剑刃/, 'B27 x7'],
  [/楼梯|阶梯|螺旋梯/, 'v0'],
  [/桥梁|大桥|吊桥/, 'm25'],
  [/走廊|通道|回廊/, 'v2'],
  [/洞窟|山洞|洞穴|隧道/, 'B33'],
  [/住宅|房子|小屋|宅邸|农场|别墅|房屋/, 'x19 v4 x27'],
  [/酒店|公寓|住宅楼|旅馆|大厦/, 'B31'],
  [/超市|商场|商店|购物/, 'B32 x29'],
  [/灯塔/, 'm12'],
  [/塔|高楼/, 'v6 B34'],
  [/图书馆|档案室/, 'v3'],
  [/城市|小镇|都市|街道|城镇|city/, 'v8 q26 B30'],
  [/学校|教室/, 'o22'],
  [/医院|病房|诊所|病床/, 'v7 B14'],
  [/棺材|墓地|陵墓/, 'x3 m22'],
  [/工厂|仓库|仓储/, 'm13 m14'],
  [/教堂|圣堂|寺庙/, 'm5'],
  [/海洋|海岸|湖泊|湖水|海面/, 'm27 B35'],
  [/森林|花园|植物园|丛林/, 'm31 v25'],
  [/细菌|病菌|微生物|微生|寄生|病毒|病原/, 'v29 e4'],
  [/孢子|蘑菇|霉菌|fungus/, 'v24'],
  [/花朵|花瓣|鲜花|玫瑰|百合|向日葵/, 'v26'],
  [/树木|树枝|树|藤蔓|plant/, 'v25 x18 x26 m31'],
  [/猫|feline/, 'v22'],
  [/狗|犬|猎狗/, 'v19'],
  [/狼/, 'b0'],
  [/鹿/, 'v18'],
  [/鸟|鸦|乌鸦|bird/, 'i4 m3'],
  [/乌龟|海龟/, 'd17'],
  [/蜥蜴|鳄鱼|reptile/, 'v15 x15'],
  [/巨蛇|蟒|蛇/, 'v28'],
  [/蝴蝶|飞蛾/, 'v20'],
  [/蜜蜂|黄蜂/, 'i28'],
  [/蟑螂|甲虫|昆虫|insect/, 'v21 m2'],
  [/蜘蛛/, 'y33 m2'],
  [/鱼|水母|aquatic/, 'v23 v27'],
  [/章鱼|触手|乌贼/, 'v27'],
  [/牛奶/, 'B19'],
  [/奶牛/, 'x25'],
  [/兔子/, 'b3'],
  [/大象/, 'b28'],
  [/咖啡|茶壶|茶杯|饮料/, 'e25 B21'],
  [/瓶|酒精|药水/, 'e21'],
  [/可乐|汽水|售货/, 'e24 x13'],
  [/糖果|糖浆|巧克力/, 'B22'],
  [/橘子|水果|柑橘/, 'B20'],
  [/苹果|食物|美食|food/, 'm30 B18 B20 B22'],
  [/针筒|针剂|注射/, 'B12'],
  [/药片|胶囊|药物/, 'B13'],
  [/钢笔|铅笔|画笔/, 'x2'],
  [/信封|信件|档案|纸张|文件|报告/, 'B17 e13'],
  [/日记|笔记|书本|书籍|图书|字典|百科|手册|小说|故事|诗歌/, 'B16 x17 e12'],
  [/艺术品|画像|绘画|画布/, 'x4'],
  [/机械|齿轮|机器人|robotic/, 'm1 m2 m3 m7 e10'],
  [/火焰|火灾|燃烧/, 'v12 x23'],
  [/幽灵|鬼魂|阴影|影子/, 'v13 x22 v17'],
  [/musical/, 'B0 B1 B2 B3 e19'],
  [/auditory|acoustic/, 'B4 B5 e17 e19'],
  [/media/, 'B6 B8 B11 e16'],
  [/document|inscription/, 'e12 e13 e30 B16 B17'],
  [/appliance/, 'B23 e24 e15'],
  [/electronic/, 'B10 B9 e2 e18'],
  [/mechanical/, 'm7 e9 e10'],
  [/building/, 'B31 v4 m13 x27 v7 B32'],
  [/portal|teleportation/, 'v9 v1 x28'],
  [/toy/, 'e28 e27 x33 e29'],
  [/weapon/, 'B25 B27 e33'],
  [/memory|telepath/, 'v34 e14 e22'],
  [/animal/, 'v18 v19 v21 v22 v20 v23'],
]

const typeSets = {
  machine: 'e9 e10 e15 e2 m0 m7 m14 m23 m35 B10',
  change: 'm19 m24 v35 v31 v32 q28 q27 x26 x10 x14',
  record: 'e12 e13 e14 q33 e30 e17 m21 B16 x17',
  space: 'v0 v1 v2 v4 v5 v6 v8 v9 v31 m17 m25 x29 B33 B35',
  time: 'e6 e7 e8 m8 m16 v0 v31 v10',
  mind: 'v13 v17 v34 e22 m16 x4 x21 x22 x8',
  light: 'v10 v12 v30 v34 v35 q28 x23 c0 B15',
  swarm: 'v20 v21 v22 v24 v27 v29 v25 x14 x26',
  gear: 'e0 e11 e21 e23 e26 e31 e32 e33 e34 e35 q30 x35',
  matter: 'v32 e5 e4 e31 v35 v29 e21 m33 B15',
}
const section = {
  clock: 'e9 e10 m6 m7 m23 m29',
  mandate: 'm18 B17 q23 x21 q33',
  spear: 'q0 q1 q21 q8 q14 q11',
  lock: 'q25 q27 q28 q32 q30',
  archive: 'v3 q33 B16 m21 e12 e13',
  cell: 'q34 q12 m15 m20',
  brass: 'm0 m1 m4 m5 m6 m35',
  physics: 'q19 q35 m19 q8 q21',
}
const agency = [
  [/咖啡机/, 'x13'],
  [/水滴/, 't2'],
  [/黑暗森林/, 't4'],
  [/信仰/, 'e11 t1'],
  [/魔戒/, 'e11'],
  [/索伦之眼|祂的注视/, 'v34'],
  [/智子/, 't3'],
  [/二向箔|降维/, 'c12 t6'],
  [/氦闪|破晓/, 'l35'],
  [/光粒/, 'o7'],
  [/核打击|核弹|末日/, 'm24 v10'],
  [/引力|平行宇宙|次元|虫洞/, 'v9 c15'],
  [/现实扭曲者|奇术/, 'm19'],
  [/现实|复制|幻象/, 'm16'],
  [/时间|停滞|回档/, 'e7 e8'],
  [/亡军|亡灵/, 'v17'],
  [/平民|撤退|转移|疏散/, 'm26'],
  [/博士|研究员|实验员/, 'q18 q19'],
  [/D级人员/, 'q20'],
  [/守卫|哨兵/, 'q21'],
  [/O-?5|委员会|议会|表决|议事|投票|决议/, 'q23 x21'],
  [/资金|钱|预算|债务|财富/, 'e32 m34'],
  [/医|治疗/, 'q13 q22'],
  [/药|记忆清除|遗忘/, 'B12 B13 e4'],
  [/混沌|分裂者/, 'q34'],
  [/间谍|密探|情报|取证/, 'q12 m20'],
  [/广播|警报|信号|通讯/, 'q9 q29'],
  [/密件|文件|文档/, 'B17 q33'],
  [/收容失效|清除|事故/, 'm24 m32'],
  [/收容|隔离|封锁|电击门/, 'q25 q28 q27'],
  [/研发|评估|科技|检验/, 'q19 m33 q27 q18'],
  [/破碎之神/, 'm5 m35'],
  [/加工|铸造|工坊|铸炉/, 'm6 m29 e9'],
  [/装甲|坦克/, 'q15'],
  [/直升机/, 'q16'],
  [/专列/, 'm8'],
  [/无人机|巡查机/, 'q8'],
  [/打击|轰炸/, 'q17'],
]
function foundation(c, hint) {
  const n = c.name,
    group = c.id.split('.')[1]
  if (c.kind == 'headquarters')
    return (
      {
        'SITE-00': 'q23',
        'SITE-01': 'q24',
        'SITE-03': 'm17',
        'SITE-19（简图版）': 'q25',
        'SITE-19（详图版）': 'q27',
        'SITE-89': 'm13',
        '北京 PEKING': 'h24',
        '纽约 NEW YORK': 'q26',
      }[n] || 'q24'
    )
  if (n.startsWith('MTF '))
    return (
      match(n, teams) ||
      { tank: 'q15 q14', bomber: 'q17', fighter: 'q16 q8', artillery: 'q11 q15' }[c.kind] ||
      'q0 q1 q3 q5 q8 q9 q11 q12 q21 q35'
    )
  const id = n.match(/^SCP-(\d+)(?![\dK])/i)?.[1]
  if (anomalies[id]) return anomalies[id]
  if (c.id.startsWith('case.')) {
    const title = c.alias
      .slice(n.length)
      .trim()
      .split(/\s+(?:safe|euclid|keter|thaumiel|neutralized|explained|other)\s/i)[0]
    return match(title, objects) || match(c.alias, objects) || typeSets[hint.art]
  }
  return (
    match(n, agency) ||
    section[group] ||
    {
      infantry: 'q18 q21 q12 q34',
      fighter: 'q16 q17',
      artillery: 'q15 q11',
      bomber: 'q17',
      tank: 'q14 q15',
      counter: 'q0 q1 q9 q32 q35',
      order: 'q29 q33 q28 q27 q30 q3 e13 q23 q18 q12 q31',
    }[c.kind]
  )
}

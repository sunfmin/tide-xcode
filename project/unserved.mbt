///|
/// The languages Foundation has data for, by each two- or three-letter code
/// it takes for them. It writes a date or a number of any other language as
/// English's, and lays it out left to right, even with its script named. A
/// test asks Foundation, and names each language that differs.
let served_languages : String = "acf af afr agq ain ak aka alb als am amh apw ar ara arb arm arn " +
  "ars as asa asm ast az aze azj ba bak bam baq bas be bel bem ben " +
  "ber bez bg bgc bho bla blo bm bn bo bod bos br bre brx bs bua " +
  "bul bur bxk bxr byn ca cat ccp ce ceb ces cgg che chi cho chr " +
  "chv cic ckb cld cmn co com cor cos cr cre crj crk crl crm cs cst " +
  "csw cv cwd cy cym cze da dan dav de deu dgo div dje doi dsb dua " +
  "dut dv dyo dz dzo ebu ee ekk el ell en eng eo epo es est et eu " +
  "eus ewe ewo fa fao fas fat ff fi fil fin fla fo fr fra fre fry " +
  "fuc ful fur fy ga gaa gaz gcf gd geo ger gl gla gle glg glv gn " +
  "gre grn gsw gu gug guj guz gv ha hat hau haw hbs hch he hea heb " +
  "hi hin hmn hr hrv hsb ht hu hun hy hye ia ibo ice id ido ie ig " +
  "ii iii ike iku ile in ina ind inh io is isc isl it ita iu iw ja " +
  "jav jaw jbo jgo ji jmc jpn jv jw ka kab kaj kal kam kan kas kat " +
  "kaz kcg kde kea kgp khk khm khq ki kik kin kio kir kk kkj kl kln " +
  "km kmr kn knn ko kok kor kpe ks ksb ksf ksh ku kur kw kxv ky lag " +
  "lao lav lb lg lij lin lit lkt lmo ln lo lrc lt ltz lu lub lug " +
  "luo lut luy lv lvs mac mai mal mar mas may mer mfe mg mgh mgo mi " +
  "mic mid mk mkd ml mlg mlt mn mni mo moh mol mon mr mri ms msa mt " +
  "mua mup mus my mya myv mzn naq nav nb nbl nd nde nds ne nep nez " +
  "nl nld nmg nn nnh nno nnp no nob nor nqo nr nso nus nv ny nya " +
  "nyn oc oci om or ori orm os osa oss pa pan pbu pcm per pes pl " +
  "plt pms pol por pqm prg ps pt pus qu que qxp raj rej rhg rm rn " +
  "ro rof roh ron ru rum run rus rw rwk sa sag sah san saq sat sbp " +
  "sc scc scn scr sd se seh ses sg sh shi shn shp si sin sjd sje " +
  "sju sk sl slk slo slv sm sme smn smo sn sna snd so som sot spa " +
  "spy sq sqi sr src srd srp srs ss ssw st su sun sv sw swa swe swh " +
  "syr szl ta tam tat te tel teo tg tgk tgl th tha ti tib tig tir " +
  "tk tl tn to tok ton tr trv ts tsn tso tt tuk tur tw twi twq tyv " +
  "tzm ug uig uk ukr ur urd uz uzb uzn vai ve vec ven vi vie vmw " +
  "vun wa wae wal wel wln wo wol wuu xh xho xnr xog xpe yav ydd yi " +
  "yid yo yor yrl yue za zgh zh zha zho zsm zu zul zyb"

///|
/// The languages Foundation has no data for that are a variety of one it
/// has, by that one's locale where they are spoken: ISO 639-3's
/// macrolanguages, each in the script and region Foundation takes the variety
/// to be of, where it has that locale. The same test asks it.
let regional_forms : Array[(String, String)] = [
  ("ar-AE", "ssh"),
  ("ar-BH", "abv"),
  ("ar-DZ", "aao arq"),
  ("ar-EG", "aec arz avl"),
  ("ar-IQ", "acm ayp"),
  ("ar-KW", "afb"),
  ("ar-LY", "ayl"),
  ("ar-MA", "ary"),
  ("ar-OM", "acx adf"),
  ("ar-SA", "acw"),
  ("ar-SD", "apd"),
  ("ar-SY", "apc"),
  ("ar-TD", "shu"),
  ("ar-TN", "aeb"),
  ("ar-YE", "acq ayh ayn"),
  ("et-EE", "vro"),
  ("ff-GN", "fuf"),
  ("ff-NE", "fuh fuq"),
  ("ff-NG", "fuv"),
  ("gn-PY", "nhd"),
  ("kln-KE", "enb eyo niq oki pko sgc tec tuy"),
  ("kpe-GN", "gkp"),
  ("luy-KE", "ida lkb lko lks lri lrm lto lts lwg nle nyd rag"),
  ("lv-LV", "ltg"),
  ("mg-MG", "bhr bmm bzc msh skg tdx tkg txy xmv xmw"),
  ("ms-BN", "kxd"),
  (
    "ms-ID",
    "bjn btj bve bvu dup hji jax kvb kvr lce lcf liw max mfb min mqg " +
    "mui pel pse vkk vkt xmm",
  ),
  ("ms-MY", "jak meo msi orn ors tmw zlm zmi"),
  ("ne-NP", "dty"),
  ("om-ET", "gax hae"),
  ("om-KE", "orc"),
  ("or-IN", "spv"),
  ("ps-AF", "pbt"),
  ("ps-PK", "pst"),
  ("qu-BO", "qul"),
  ("qu-EC", "qud qug quw qvi qvj qvz qxl qxr"),
  (
    "qu-PE",
    "qub quf quk qup qur qux quy qva qvc qve qvh qvl qvm qvn qvo qvp " +
    "qvs qvw qwa qwc qwh qws qxa qxc qxh qxn qxo qxt qxu qxw",
  ),
  ("raj-IN", "bgq hoj wbr"),
  ("sc-IT", "sdc sdn sro"),
  ("sq-XK", "aln"),
  ("syr-IQ", "aii"),
  ("uz-AF", "uzs"),
  ("za-CN", "zhn zyj"),
  ("zh-CN", "cdo cjy cnp csp czh gan hak hnm hsn luh nan sjc"),
  ("zh-Hant-CN", "lzh"),
]

///|
/// Where Foundation has the language of one of `regional_forms` in another
/// script too: that form, the script, and Foundation's nearest locale in it.
/// The same test asks it.
let other_scripts : Array[(String, String, String)] = [
  ("ff-GN", "Adlm", "ff-Adlm-GN"),
  ("ff-NE", "Adlm", "ff-Adlm-NE"),
  ("ff-NG", "Adlm", "ff-Adlm-NG"),
  ("ms-BN", "Arab", "ms-Arab-BN"),
  ("ms-ID", "Arab", "ms-Arab-MY"),
  ("ms-MY", "Arab", "ms-Arab-MY"),
  ("uz-AF", "Cyrl", "uz-Cyrl-UZ"),
  ("uz-AF", "Latn", "uz-UZ"),
  ("zh-CN", "Hant", "zh-Hant"),
  ("zh-Hant-CN", "Hans", "zh-CN"),
]

///|
/// Whether `words`, joined by spaces, hold `word`.
fn holds(words : String, word : String) -> Bool {
  words.split(" ").any(w => w == word)
}

///|
/// The language `locale` starts with.
fn language_of(locale : String) -> String {
  locale.split("-").next().map(l => l.to_owned()).unwrap_or(locale)
}

///|
/// The script `locale` names.
fn script_of(locale : String) -> String? {
  match locale.split("-").to_array() {
    [_, script, ..] if script.length() == 4 => Some(script.to_owned())
    _ => None
  }
}

///|
/// The platform's nearest locale to one whose language it has no data for,
/// when that is a variety of one it has: in the script `locale` names, or
/// the traditional Chinese of its region, where the platform has it.
fn nearest(locale : String) -> String? {
  let language = language_of(locale)
  guard regional_forms.iter().find_first(f => holds(f.1, language))
    is Some((form, _)) else {
    None
  }
  let script = match script_of(locale) {
    None if locale.split("-").any(p => p is ("HK" | "MO" | "TW")) =>
      Some("Hant")
    named => named
  }
  let other = other_scripts
    .iter()
    .find_first(o => o.0 == form && Some(o.1) == script)
  Some(other.map(o => o.2).unwrap_or(form))
}

///|
/// The languages the system offers a person in Nastaliq, the script `Aran`,
/// and draws in Naskh in a locale that names `Arab`: each, the language as
/// offered, and whether an app in that locale opens in it for a person who
/// chose the one offered, or in English. A test asks the system.
let nastaliq_languages : Array[(String, String, Bool)] = [
  ("ks", "ks", true),
  ("pa", "pa-Aran", false),
  ("ur", "ur", true),
]

///|
/// The warning for `locale` where it names in `Arab` one of
/// `nastaliq_languages`, and none of `locales` is the language as offered.
fn naskh_warning(locale : String, locales : FixedArray[String]) -> String? {
  guard script_of(locale) is Some("Arab") else { None }
  let language = language_of(locale)
  guard nastaliq_languages.iter().find_first(n => n.0 == language)
    is Some((_, offered, opens)) else {
    None
  }
  guard !locales.any(l => {
    language_of(l) == language && script_of(l) == script_of(offered)
  }) else {
    None
  }
  let english = if opens { "" } else { "the app opens in English, and " }
  Some(
    "the system offers no language `\{locale}`, but `\{offered}`, the same language and writing: for a person who chose that, \{english}the words of `\{locale}` are drawn in Naskh, not in the Nastaliq they read; name `\{offered}` in place of `\{locale}` (`tide-xcode help scripts`)",
  )
}

///|
/// A warning for each of `locales` whose language the platform has no data
/// for, whatever the script and region it names: what falls back in it, and
/// the platform's nearest locale, when its language is a variety of one the
/// platform has. And one for each in Naskh whose language the system offers
/// in Nastaliq.
pub fn locale_warnings(locales : FixedArray[String]) -> Array[String] {
  let found = []
  for locale in locales {
    let language = language_of(locale)
    if !holds(served_languages, language) {
      let instead = match nearest(locale) {
        Some(nearest) =>
          "`\{nearest}` is the nearest the platform has data for: name it in place of `\{locale}` for its dates, numbers and direction"
        None =>
          "keep it if that suits the language, or name a locale the platform has data for"
      }
      found.push(
        "the platform has no data for the locale `\{locale}`: its dates and numbers are written as English and its screens laid out left to right, whatever its script; \{instead}",
      )
    }
    if naskh_warning(locale, locales) is Some(warning) {
      found.push(warning)
    }
  }
  found
}

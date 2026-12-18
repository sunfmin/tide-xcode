// The taste judge calibrated (bench/README.md, ADR 0020): each pair of a
// known set asked of the reviewer in both orders, as `review run` asks a
// comparison, and scored by the pure review package.

///|
/// `path` with a leading `~/` read as the home directory.
fn home(path : String) -> String {
  match path.strip_prefix("~/") {
    Some(rest) => "\{@env.get_env_vars().get("HOME").unwrap_or("")}/\{rest}"
    None => path
  }
}

///|
/// A known pair's side as a comparison shows it: a capture of kept evidence
/// as `review request` writes it, or a picture alone; its image the set's
/// neutral copy.
async fn shown(
  id : String,
  side : @review.Shown,
  kept : Map[String, @review.Evidence],
) -> Json {
  match side {
    Pictured(image) => @review.pictured(id, home(image))
    Captured(evidence~, capture~, image~) => {
      let path = home(evidence)
      let e = match kept.get(path) {
        Some(e) => e
        None => {
          let e = read_evidence(path, "the kept evidence of `\{id}`")
          kept[path] = e
          e
        }
      }
      guard e.captures().iter().find_first(c => c.id() == capture) is Some(c) &&
        ToJson::to_json(c) is Object(o) else {
        raise Stop(
          @core.Answer::input(
            @input.BadInput("\{evidence} holds no capture `\{capture}`"),
          ),
        )
      }
      o["image"] = Json::string(home(image))
      Json::object(o)
    }
  }
}

///|
/// `bench calibrate`: the set at `flags["set"]` asked of the reviewer
/// `TIDE_XCODE_REVIEWER` names, every comparison at once, at most
/// `@core.reviewer_pool` running; answers the whole set's score, each
/// source's, and each pair's two answers. One line of it is kept in the
/// record's `calibration.jsonl`, to compare a change of the judge with the
/// run before it.
pub async fn calibrate(flags : Map[String, String]) -> Json {
  let path = flags.get("set").unwrap_or("bench/calibration/known.json")
  let set = read(path, "the calibration set", @review.known_set)
  guard @env.get_env_var(@core.reviewer_variable) is Some(reviewer) &&
    reviewer != "" else {
    raise unavailable("no reviewer: \{@core.reviewer_variable} is not set")
  }
  let kept = Map([])
  let asked = []
  for i, k in set {
    let (better, worse) = k.sides()
    asked.append(
      k.asked(i, shown(k.id(), better, kept), shown(k.id(), worse, kept)),
    )
  }
  let answers = @scratch.with_dir("calibrate", async fn(dir) {
    let start = @async.now()
    say(
      "bench calibrate: asking \{asked.length()} comparisons of \{set.length()} pairs, at most \{@core.reviewer_pool} at once",
    )
    let mut done = 0
    @async.all(
      asked.map(c => {
        () => {
          let answer = ask_twice(
            reviewer,
            c.text(),
            input="\{dir}/\{c.digest().replace_all(old=":", new="-")}.json",
            question="comparison \{c.digest()}",
            answer="preference",
            json => @review.Preference::read(json, c),
          )
          done += 1
          say(@review.progress(done, asked.length(), @async.now() - start))
          answer
        }
      }),
      max_concurrency=@core.reviewer_pool,
    )
  })
  let (all, by) = @review.calibrate(set, answers)
  let pairs : Array[Json] = set.mapi((i, k) => {
    let answer = (p : @review.Preference?) => {
      match p {
        Some(p) => ToJson::to_json(p)
        None => Json::null()
      }
    }
    {
      "id": Json::string(k.id()),
      "expected": ToJson::to_json(@review.expected(i)),
      "new_first": answer(answers[2 * i]),
      "approved_first": answer(answers[2 * i + 1]),
    }
  })
  let score : Json = {
    "set": Json::string(path),
    "reviewer": Json::string(reviewer),
    "instructions": Json::string(
      @review.digest(@review.comparison_instructions),
    ),
    "at": Json::number(@env.now().to_double()),
    "all": ToJson::to_json(all),
    "by_source": Json::object(
      Map::from_array(by.map(s => (s.0, ToJson::to_json(s.1)))),
    ),
  }
  let record = flags.get("record").unwrap_or(default_record())
  @fs.mkdir(record, recursive=true, permission=0o755) catch {
    _ => ()
  }
  let line = "\{score.stringify()}\n"
  let log = "\{record}/calibration.jsonl"
  let before = if @fs.exists(log) { @fs.read_text(log) } else { "" }
  put_whole(log, before + line)
  guard score is Object(o) else { score }
  o["pairs"] = Json::array(pairs)
  Json::object(o)
}

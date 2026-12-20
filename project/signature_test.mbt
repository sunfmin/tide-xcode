///|
/// A rain gauge's plan: its own brief, its signature a tap on Year.
let gauge_plan : String =
  #|# Design plan
  #|
  #|## Brief
  #|
  #|A rain gauge's log, one reading each morning.
  #|
  #|## Core tasks
  #|
  #|- Signature interaction: a tap on Year turns the chart into the year's twelve months, from `list-loaded`: `range-year`
  #|- Read this morning's rain: `list-loaded`
  #|- Open a morning: `detail`
  #|

///|
/// The gauge's sources: a scenario that sends `.span(.year)`, the reducer
/// case that sets `state.span`, and the screen, with `extra` after the
/// picker that changes it.
fn gauge_sources(extra : String) -> Array[(String, String)] {
  [
    (
      "Sources/GaugeApp/Scenarios.swift",
      (
        #|        Scenario(
        #|            "range-year", "Year turns the chart", state: AppState(list: .loaded(sample)),
        #|            fixtures: loadsSample,
        #|            steps: [.send(.span(.year))],
        #|            expect: [.screen("list")]
        #|        ),
      ),
    ),
    (
      "Sources/GaugeApp/Model.swift",
      (
        #|        switch action {
        #|        case .span(let span):
        #|            state.span = span
        #|            guard case .loaded = state.list else { return }
        #|        case .open(id: let id):
        #|            state.path.append(.detail(id))
        #|        }
      ),
    ),
    (
      "Sources/GaugeApp/Screens.swift",
      (
        #|        Picker(selection: Binding(get: { span }, set: { send(.span($0)) })) {
        #|            Text("Month").tag(Span.month)
        #|        }
        #|        .pickerStyle(.segmented)
      ) +
      extra,
    ),
  ]
}

///|
test "a signature that changes its state in one frame, with no haptic, is warned of by name" {
  let found = @project.signature_warnings(gauge_plan, gauge_sources(""))
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("`range-year` sends `.span`"), msg=found[0])
  // `.loaded` in `guard case .loaded = state.list` is a pattern, no member.
  assert_true(
    found[0].contains("whose reducer case reads `span`, `list`, and no view"),
    msg=found[0],
  )
  assert_true(found[0].contains("its own haptic"), msg=found[0])
  assert_true(found[0].contains("its own motion"), msg=found[0])
}

///|
test "a signature whose state has its own haptic and motion passes" {
  let felt = "\n        .sensoryFeedback(.selection, trigger: span)"
  let moved = "\n        .animation(.snappy, value: span)"
  assert_eq(
    @project.signature_warnings(gauge_plan, gauge_sources(felt + moved)),
    [],
  )
  // A haptic alone leaves the motion to name; an animation keyed on another
  // state is none.
  let half = @project.signature_warnings(
    gauge_plan,
    gauge_sources(felt + "\n        .animation(.snappy, value: path)"),
  )
  assert_eq(half.length(), 1)
  assert_true(!half[0].contains("its own haptic"), msg=half[0])
  assert_true(half[0].contains("its own motion"), msg=half[0])
  // A haptic on another state is none either.
  let other = @project.signature_warnings(
    gauge_plan,
    gauge_sources(
      "\n        .sensoryFeedback(.selection, trigger: path)" + moved,
    ),
  )
  assert_true(other[0].contains("its own haptic"), msg=other[0])
  // The action sent inside `withAnimation` moves it too.
  let wrapped = gauge_sources(felt).map(f => {
    (
      f.0,
      f.1.replace(
        old="send(.span($0))",
        new="withAnimation { send(.span($0)) }",
      ),
    )
  })
  assert_eq(@project.signature_warnings(gauge_plan, wrapped), [])
}

///|
test "a plan line saying why there is no haptic answers it" {
  let plan = gauge_plan +
    "\nNo haptic, because the log is read in a quiet room.\n"
  let moved = "\n        .animation(.snappy, value: span)"
  assert_eq(@project.signature_warnings(plan, gauge_sources(moved)), [])
  // It answers the haptic alone.
  let still = @project.signature_warnings(plan, gauge_sources(""))
  assert_true(!still[0].contains("its own haptic"), msg=still[0])
}

///|
test "the starter's plan, and a signature sending no action, are not read" {
  let starter = @project.template_text(@project.plan_path)
  assert_eq(
    @project.signature_warnings(starter, [
      (
        "Sources/TodoApp/Scenarios.swift",
        @project.template_text("Sources/TideStarterApp/Scenarios.swift"),
      ),
    ]),
    [],
  )
  let still = gauge_sources("").map(f => {
    (f.0, f.1.replace(old="steps: [.send(.span(.year))],", new=""))
  })
  assert_eq(@project.signature_warnings(gauge_plan, still), [])
}

///|
/// A dutar's restring: its reducer case writes one item's field,
/// `items[index].days = 0`, and the screen, with `extra`, reads it.
fn restring_sources(extra : String) -> Array[(String, String)] {
  [
    (
      "Sources/DutarApp/Scenarios.swift",
      (
        #|        Scenario(
        #|            "restring", "Mark it restrung", state: AppState(list: .loaded(sample)),
        #|            steps: [.send(.restring(id: sample[0].id))],
        #|            expect: [.screen("detail")]
        #|        ),
      ),
    ),
    (
      "Sources/DutarApp/Model.swift",
      (
        #|        case .restring(id: let id):
        #|            guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
        #|            var items = state.items
        #|            items[index].days = 0
        #|            state.list = .loaded(items)
        #|        case .delete(id: let id):
        #|            guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
      ),
    ),
    (
      "Sources/DutarApp/Screens.swift",
      (
        #|        Button("Mark Restrung Today") { send(.restring(id: item.id)) }
        #|            .buttonStyle(.borderedProminent)
      ) +
      extra,
    ),
  ]
}

///|
test "a haptic and motion on the item field the signature's case writes pass" {
  let plan = gauge_plan.replace(
    old="from `list-loaded`: `range-year`",
    new="from `detail`: `restring`",
  )
  let both = "\n        .sensoryFeedback(.success, trigger: item.days)" +
    "\n        .animation(.spring(duration: 0.6), value: item.days)"
  assert_eq(@project.signature_warnings(plan, restring_sources(both)), [])
  // With neither, it is still warned, and the field is named.
  let none = @project.signature_warnings(plan, restring_sources(""))
  assert_eq(none.length(), 1)
  assert_true(none[0].contains("`days`"), msg=none[0])
  assert_true(none[0].contains("its own haptic"), msg=none[0])
  assert_true(none[0].contains("its own motion"), msg=none[0])
}

///|
test "a field the signature's case assigns through an optional chain or a force unwrap counts" {
  let plan = gauge_plan.replace(
    old="from `list-loaded`: `range-year`",
    new="from `detail`: `restring`",
  )
  for mark in ["?", "!"] {
    let sources = extra => {
      restring_sources(extra).map(f => {
        (
          f.0,
          f.1.replace(
            old="items[index].days = 0",
            new="items[index].quote\{mark}.agreed = true",
          ),
        )
      })
    }
    for field in ["item.quote", "quote.agreed"] {
      let both = "\n        .sensoryFeedback(.success, trigger: \{field})" +
        "\n        .animation(.snappy, value: \{field})"
      assert_eq(@project.signature_warnings(plan, sources(both)), [])
    }
    // With neither, it is still warned, and both fields are named.
    let none = @project.signature_warnings(plan, sources(""))
    assert_eq(none.length(), 1)
    assert_true(none[0].contains("`quote`, `agreed`"), msg=none[0])
  }
}

///|
test "a field assigned on a call's result counts, one only read at the source's end does not" {
  let sources = gauge_sources("").map(f => {
    if f.0.has_suffix("Model.swift") {
      (
        f.0,
        (
          #|        case .span(let span):
          #|            chart(span).wet = true
          #|            state.span = last.rain
        ),
      )
    } else {
      f
    }
  })
  let found = @project.signature_warnings(gauge_plan, sources)
  assert_eq(found.length(), 1)
  assert_true(
    found[0].contains("reads `span`, `wet`, and no view"),
    msg=found[0],
  )
}

///|
test "a field the signature's case changes by a mutating method counts" {
  let plan = gauge_plan.replace(
    old="from `list-loaded`: `range-year`",
    new="from `detail`: `restring`",
  )
  let sources = (change, extra) => {
    restring_sources(extra).map(f => {
      (f.0, f.1.replace(old="items[index].days = 0", new=change))
    })
  }
  for
    change in [
      "items[index].dark.remove(tube)", "items[index].dark.insert(tube)", "items[index].dark.append(tube)",
      "items[index].dark.removeAll()", "items[index].dark.removeAll { $0 == tube }",
      "items[index].dark.toggle()", "items[index].dark.formUnion(tubes)", "items[index].dark\n                .remove(tube)",
      "items[index].dark?.remove(tube)", "items[index].dark[row].insert(tube)", "items[index].dark[row, default: []].append(tube)",
    ] {
    let both = "\n        .sensoryFeedback(.success, trigger: item.dark)" +
      "\n        .animation(.snappy, value: item.dark)"
    assert_eq(
      @project.signature_warnings(plan, sources(change, both)),
      [],
      msg=change,
    )
    // With neither, it is still warned, and the field is named, its method not.
    let none = @project.signature_warnings(plan, sources(change, ""))
    assert_eq(none.length(), 1, msg=change)
    assert_true(
      none[0].contains("reads `items`, `list`, `dark`, and no view"),
      msg=none[0],
    )
  }
  // A method that only reads the field changes nothing, nor does a member
  // named as a mutating method and not called.
  for
    change in [
      "let lit = items[index].dark.contains(tube)", "let lit = items[index].dark?.union(tubes)",
      "let lit = items[index].dark[row]", "let undo = items[index].dark.remove",
    ] {
    let none = @project.signature_warnings(plan, sources(change, ""))
    assert_true(
      none[0].contains("reads `items`, `list`, and no view"),
      msg=none[0],
    )
  }
}

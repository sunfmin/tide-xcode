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
  assert_true(
    found[0].contains("whose reducer case reads `span`, `list`"),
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

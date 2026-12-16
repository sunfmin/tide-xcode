///|
/// A capability module `add` writes into a project: production Swift in the
/// app library behind a replaceable dependency, its fixtures and its flow's
/// scenarios (ADR 0013).
#derive(Eq, Debug)
pub(all) enum Module {
  Data
  Api
  Consent
  Account
  Purchase
  Analytics
  Support
  Push
}

///|
/// Every module, in the order the manual lists them and a project's
/// manifest keeps them.
pub fn Module::all() -> Array[Module] {
  [Data, Api, Consent, Account, Purchase, Analytics, Support, Push]
}

///|
/// The module `code` names, as the manifest and `add` write it.
pub fn Module::parse(code : String) -> Module? {
  Module::all().iter().find_first(m => @help.Table::code(m) == code)
}

///|
/// Its directory and type prefix in the template: `Sources/<Name>App/<tag>/`,
/// `<tag>Flow`, the scenes library `<Name><tag>Scenes`.
pub fn Module::tag(self : Module) -> String {
  match self {
    Data => "Data"
    Api => "API"
    Consent => "Consent"
    Account => "Account"
    Purchase => "Purchase"
    Analytics => "Analytics"
    Support => "Support"
    Push => "Push"
  }
}

///|
/// The modules it needs declared first: `add` refuses it without them.
pub fn Module::requires(self : Module) -> Array[Module] {
  match self {
    Data | Api | Consent | Account => []
    Purchase => [Account]
    Analytics | Support => [Consent]
    Push => [Consent, Account]
  }
}

///|
/// What its live dependency reads from the environment (or a build
/// setting the app's Info.plist carries), never from the project's files.
pub fn Module::environment(self : Module) -> Array[String] {
  match self {
    Data | Consent | Purchase => []
    Api => ["API_BASE_URL", "API_TOKEN"]
    Account => ["CHINA_LOGIN_APP_ID"]
    Analytics => ["ANALYTICS_ENDPOINT"]
    Support => ["SUPPORT_ENDPOINT"]
    Push => ["PUSH_REGISTRATION_ENDPOINT"]
  }
}

///|
/// The replaceable dependency and its live implementation, as the module's
/// Swift names them.
pub fn Module::dependency(self : Module) -> (String, String) {
  match self {
    Data => ("DataStorage", "FileStorage")
    Api => ("HTTPTransport", "URLSessionTransport")
    Consent => ("ConsentStore", "LiveConsentStore")
    Account => ("AccountClient", "LiveAccountClient")
    Purchase => ("PurchaseClient", "LivePurchaseClient")
    Analytics => ("AnalyticsSink", "HTTPAnalyticsSink")
    Support => ("SupportClient", "LiveSupportClient")
    Push => ("PushClient", "LivePushClient")
  }
}

///|
/// The Apple pages its constraints come from, each read 2026-12-13.
pub fn Module::sources(self : Module) -> Array[String] {
  match self {
    Data =>
      [
        "https://developer.apple.com/documentation/foundation/filemanager/searchpathdirectory/applicationsupportdirectory",
      ]
    Api =>
      [
        "https://developer.apple.com/documentation/foundation/urlsession", "https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity",
      ]
    Consent =>
      [
        "https://developer.apple.com/app-store/user-privacy-and-data-use/", "https://developer.apple.com/documentation/bundleresources/privacy-manifest-files",
      ]
    Account =>
      [
        "https://developer.apple.com/documentation/authenticationservices/implementing-user-authentication-with-sign-in-with-apple",
        "https://developer.apple.com/app-store/review/guidelines/#login-services",
        "https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple",
      ]
    Purchase =>
      [
        "https://developer.apple.com/documentation/storekit/in-app-purchase", "https://developer.apple.com/documentation/storekittest/sktestsession",
        "https://developer.apple.com/app-store/review/guidelines/#in-app-purchase",
      ]
    Analytics =>
      [
        "https://developer.apple.com/app-store/user-privacy-and-data-use/", "https://developer.apple.com/documentation/apptrackingtransparency",
      ]
    Support =>
      ["https://developer.apple.com/app-store/review/guidelines/#support"]
    Push =>
      [
        "https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications",
        "https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns",
        "https://developer.apple.com/design/human-interface-guidelines/notifications",
      ]
  }
}

///|
pub impl @help.Table for Module with fn code(self) {
  match self {
    Data => "data"
    Api => "api"
    Consent => "consent"
    Account => "account"
    Purchase => "purchase"
    Analytics => "analytics"
    Support => "support"
    Push => "push"
  }
}

///|
pub impl @help.Table for Module with fn help(self) {
  match self {
    Data =>
      "A versioned schema (`StoredData.version`) with a migration step from each older version, a backup kept while one runs, the data put back as it was when a step fails, and read-only opening when the storage refuses writes. Tests open a fixture of each older version."
    Api =>
      "A typed client generated from `api/openapi.json`, an OpenAPI 3 document the project owns: each operation a method of `APIClient`, each schema of `components` a type under `API`, each status the error it means. Edit the document, then run `upgrade`; a document it cannot read is refused naming where."
    Consent =>
      "The privacy choice, asked before anything is collected: `ConsentState` is `undecided` until the user decides, permits no purpose until then, and every collector (analytics, support's diagnostics, push) asks it first. An event before the choice is dropped, never queued."
    Account =>
      "Sign in with Apple and a China-market login (the owner links its SDK) behind one `AccountClient`, each with cancelled and denied fixtures. An app offering a third-party login offers Sign in with Apple beside it."
    Purchase =>
      "StoreKit 2: products, a purchase carrying the account's token, restore, and the entitlement each leaves (active, expired, revoked, pending under Ask to Buy). `StoreKit/Products.storekit` declares the products; its tests run the live client against it in a macOS test host, no real purchase made. Signed out, it offers Sign In: the app's shell opens the account screen on the flow's `signIn`."
    Analytics =>
      "Typed events generated from `analytics/tracking-plan.json`, each queued only while consent permits analytics and sent in batches; a failed batch waits for the next. First-party analytics only: tracking across other companies' apps needs App Tracking Transparency, which this module does not do. While collection is off it offers Privacy Choices: the app's shell opens them on the flow's `openPrivacyChoices`."
    Support =>
      "A message to support, its draft kept until sent, with app and system versions attached only while consent permits diagnostics."
    Push =>
      "Remote notifications asked for only with the user's consent and an account: the app's own question first, then the system's prompt, then APNs registration and the token uploaded for the account. A refusal offers the app's notification settings: the app's shell opens them, by `LivePushClient.openSettings()`, on the flow's `openSettings`. Without consent or an account it offers the screen that gives it, which the shell opens on `openPrivacyChoices` and `signIn`."
  }
}

///|
/// The fixtures every module's dependency has, and its flow a scenario on
/// each: `<module>-<fixture>`.
pub let fixtures : Array[String] = [
  "success", "cancellation", "denial", "recovery",
]

///|
/// Whether template path `path` is `m`'s.
fn Module::holds(self : Module, path : String) -> Bool {
  let tag = self.tag()
  let own = [
    "Sources/\{template_name}App/\{tag}/",
    "Sources/\{template_name}\{tag}Scenes/",
    "Tests/\{template_name}AppTests/\{tag}Tests.swift",
  ]
  match self {
    Api => own.push("api/")
    Analytics => own.push("analytics/")
    Purchase => own.push("StoreKit/")
    _ => ()
  }
  own.iter().any(prefix => path.has_prefix(prefix))
}

///|
/// The module template path `path` belongs to; `None` for the base's.
pub fn module_of(path : String) -> Module? {
  Module::all().iter().find_first(m => m.holds(path))
}

///|
/// The marker that ends a line of a base file only `m` needs, such as its
/// scenes library in Package.swift.
fn Module::marker(self : Module) -> String {
  "// tide-module: \{@help.Table::code(self)}"
}

///|
/// `text` without the lines marked for a module `m` does not declare.
fn only_declared(text : String, m : Manifest) -> String {
  let marked = Module::all().filter(x => !m.modules.contains(x))
  if marked.iter().all(x => !text.contains(x.marker())) {
    return text
  }
  text
  .split("\n")
  .filter(line => marked.iter().all(x => !line.has_suffix(x.marker())))
  .map(s => s.to_owned())
  .collect()
  .join("\n")
}

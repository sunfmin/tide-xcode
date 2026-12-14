// The sample content every preview, scenario, capture and store screenshot
// shows, in one place: what a person using the app would really keep.
// Expiry is in days after the reference day (`Pantry.referenceDay`).

extension Pantry {
    /// A normal week's pantry: something expired, something soon, the rest fine.
    static let sample = [
        Item("item-milk", "Oat milk", .fridge, quantity: "1 carton", expires: 2, note: "Opened on Saturday."),
        Item("item-yogurt", "Greek yogurt", .fridge, quantity: "500 g", expires: -1),
        Item("item-spinach", "Baby spinach", .fridge, quantity: "1 bag", expires: 0),
        Item("item-cheddar", "Mature cheddar", .fridge, quantity: "200 g", expires: 18),
        Item("item-peas", "Garden peas", .freezer, quantity: "750 g", expires: 120),
        Item("item-salmon", "Salmon fillets", .freezer, quantity: "2 fillets", expires: 45, note: "Thaw overnight in the fridge."),
        Item("item-pasta", "Penne", .cupboard, quantity: "500 g", expires: 300),
        Item("item-tomatoes", "Chopped tomatoes", .cupboard, quantity: "3 tins", expires: 410),
        Item("item-bread", "Sourdough loaf", .cupboard, quantity: "Half a loaf", expires: 1),
    ]

    /// A name and note too long for one line: every screen decides to wrap them.
    static let longItem = Item(
        "item-long",
        "Leftover homemade vegetable lasagne from Sunday lunch with Grandma",
        .fridge, quantity: "3 portions", expires: 1,
        note: "Reheat at 180 °C for 25 minutes, covered with foil so the top doesn’t burn. Grandma says it freezes well too, if we don’t finish it by Wednesday."
    )

    /// More items than a screen holds.
    static let many: [Item] = sample + [
        ("Butter", Location.fridge, "250 g", 30), ("Free-range eggs", .fridge, "6 eggs", 9),
        ("Hummus", .fridge, "1 tub", 3), ("Carrots", .fridge, "1 kg", 12),
        ("Frozen raspberries", .freezer, "300 g", 200), ("Vanilla ice cream", .freezer, "1 tub", 90),
        ("Chicken thighs", .freezer, "6 pieces", 60), ("Basmati rice", .cupboard, "1 kg", 500),
        ("Rolled oats", .cupboard, "750 g", 240), ("Peanut butter", .cupboard, "1 jar", 150),
        ("Dark chocolate", .cupboard, "2 bars", 180), ("Coconut milk", .cupboard, "2 tins", 365),
    ].enumerated().map { Item("item-\($0.offset + 10)", $0.element.0, $0.element.1, quantity: $0.element.2, expires: $0.element.3) }

    /// What the add-item scenario types.
    static let added = Draft(name: "Strawberries", location: .fridge, quantity: "400 g", expires: 3, note: "For Saturday’s cake.")
    /// What the service says when it fails.
    static let failure = "The server didn’t answer. Check your connection and try again."
}

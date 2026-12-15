// The sample content every preview, scenario, capture and store screenshot
// shows, in one place: what a person using the app would really write.
// Replace it with the app's own; nothing else holds sample text.

extension TideStarter {
    /// A short list, one item done.
    static let sample = [
        Item("item-first", "Book the dentist for next week"),
        Item("item-second", "Return the library books", done: true),
        Item("item-third", "Buy oat milk, eggs and coffee beans"),
    ]

    /// A title too long for one line: every screen decides to wrap it.
    static let longTitle = Item(
        "item-long",
        "Call the landlord about the dripping kitchen tap and ask whether the plumber can come before Friday afternoon"
    )

    /// More items than a screen holds.
    static let many: [Item] = sample + [
        "Renew the car insurance", "Pick up the dry cleaning", "Send Grandma a birthday card",
        "Water the balcony plants", "Pay the electricity bill", "Back up the laptop",
        "Book a table for Saturday", "Return the hiking boots", "Order new contact lenses",
        "Plan the weekend bike ride", "Fix the squeaky bedroom door", "Change the air filter",
        "Cancel the unused gym membership", "Print the boarding passes", "Clean out the fridge",
    ].enumerated().map { Item("item-\($0.offset + 4)", $0.element, done: $0.offset % 4 == 1) }

    /// What the add-item scenario types.
    static let added = "Pick up the birthday cake"
    /// What the edit-item scenario renames the first item to.
    static let renamed = "Book the dentist for Tuesday morning"
    /// Why a load failed: a key of the string catalog.
    static let failure = "The server didn’t answer. Check your connection and try again."
}

import TideScene

// The sample content every preview, scenario, capture and store screenshot
// shows, in one place: what a person using the app would really write.
// Replace it with the app's own; nothing else holds sample text.
//
// Each text is its source-language words here, and a key of
// `Sample.xcstrings`, which holds it in each other locale: written as a
// person there would write it, their names, shops and dishes, never
// translated word for word. The host builds each scenario in the locale it
// draws it in (`SampleLocale`), so its IDs and expectations are the same in
// all of them. A locale the catalog lacks shows the source's words, and
// `check` lists them; mark an entry `shouldTranslate: false` where the words
// are the same everywhere (a chemical symbol, a ratio, a name).

extension TideStarter {
    /// What a person has after some months of use, the list's first screen
    /// and the store's screenshots: of a to-do list, worked down as it
    /// grows, a few open at once, one done. Dozens for a bookshelf.
    static var sample: [Item] {
        [
            Item("item-first", words("Book the dentist for next week")),
            Item("item-second", words("Return the library books"), done: true),
            Item("item-third", words("Buy oat milk, eggs and coffee beans")),
        ]
    }

    /// A title too long for one line: every screen decides to wrap it.
    static var longTitle: Item {
        Item(
            "item-long",
            words("Call the landlord about the dripping kitchen tap and ask whether the plumber can come before Friday afternoon")
        )
    }

    /// More items than the largest screen holds at the base text size: a
    /// 13-inch iPad's sidebar holds about 22 rows, a Mac window 15, so
    /// every capture of `list-many` scrolls (`many_fits`).
    static var many: [Item] {
        sample + [
            "Renew the car insurance", "Pick up the dry cleaning", "Send Grandma a birthday card",
            "Water the balcony plants", "Pay the electricity bill", "Back up the laptop",
            "Book a table for Saturday", "Return the hiking boots", "Order new contact lenses",
            "Plan the weekend bike ride", "Fix the squeaky bedroom door", "Change the air filter",
            "Cancel the unused gym membership", "Print the boarding passes", "Clean out the fridge",
            "Defrost the freezer", "Call Mum on Sunday", "Get the bike tyres pumped",
            "Book the car's service", "Sort the recycling", "Ask Sam for the spare keys",
            "Buy a present for Lena's wedding", "Descale the kettle", "Take the old jackets to charity",
            "Reply to the school about the trip", "Hang the hallway mirror", "Renew the passport",
        ].enumerated().map { Item("item-\($0.offset + 4)", words($0.element), done: $0.offset % 4 == 1) }
    }

    /// What the add-item scenario types.
    static var added: String { words("Pick up the birthday cake") }
    /// What the edit-item scenario renames the first item to.
    static var renamed: String { words("Book the dentist for Tuesday morning") }
    /// Why a load failed: a key of the string catalog.
    static let failure = "The server didn’t answer. Check your connection and try again."
}

/// `source`'s words in the locale the scenarios are built in.
private func words(_ source: String) -> String {
    SampleLocale.words(source, bundle: .module)
}

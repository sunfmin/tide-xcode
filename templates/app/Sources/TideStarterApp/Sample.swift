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
    /// grows, a few open at once, one done. Dozens for a bookshelf. Each
    /// with a note, what its opened item shows that its row does not.
    static var sample: [Item] {
        [
            Item(
                "item-first", words("Book the dentist for next week"),
                note: words("Dr Patel's surgery opens at 8. Ask about the filling that came loose, and whether a morning slot is free.")
            ),
            Item(
                "item-second", words("Return the library books"),
                note: words("Three are due on the 14th; the renewed one can wait until the end of the month."), done: true
            ),
            Item(
                "item-third", words("Buy oat milk, eggs and coffee beans"),
                note: words("The beans from the market stall, not the supermarket's. A dozen eggs for the weekend's baking.")
            ),
        ]
    }

    /// A title too long for one line: every screen decides to wrap it.
    static var longTitle: Item {
        Item(
            "item-long",
            words("Call the landlord about the dripping kitchen tap and ask whether the plumber can come before Friday afternoon")
        )
    }

    /// A note longer than an iPhone's screen: its page and its editor scroll.
    static var longNote: Item {
        Item("item-packing", words("Pack for Lisbon"), note: words("""
        Passports and the train tickets
        Travel insurance letter
        Phone chargers and the adapter
        Headphones
        Two paperbacks
        Reading glasses
        Sunglasses
        Sun hats
        Sun cream
        Toothbrushes and toothpaste
        Shampoo
        Razor
        Plasters and painkillers
        Hay fever tablets
        Seven T-shirts
        Two jumpers
        Linen trousers
        Shorts
        Swimming things
        Beach towels
        Pyjamas
        Socks and underwear
        Walking shoes
        Sandals
        Light raincoats
        Folding umbrella
        Water bottles
        Snacks for the train
        Playing cards
        Camera and its spare battery
        House keys for Sam
        Laundry bag
        Empty tote for the market
        Address of the flat, on paper
        """))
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
    /// What the add-item scenario notes of the item it adds.
    static var addedNote: String { words("Chocolate, with Lena's name on it. The bakery closes at 6.") }
    /// Why a load failed: a key of the string catalog.
    static let failure = "The server didn’t answer. Check your connection and try again."
}

/// `source`'s words in the locale the scenarios are built in.
private func words(_ source: String) -> String {
    SampleLocale.words(source, bundle: .module)
}

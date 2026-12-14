// The sample content every preview, scenario, capture and store screenshot
// shows, in one place: what a person keeping houseplants would really write.

extension PlantCare {
    /// Today in every sample: a fixed day, so captures agree.
    static let today = 9_475

    /// A few plants: one overdue, one due today, the rest later.
    static let sample = [
        Plant("plant-monstera", "Monstera", room: "Living room", every: 7, wateredDay: today - 9,
              note: "Likes a soak, then let the top few centimetres dry out."),
        Plant("plant-basil", "Basil", room: "Kitchen window", every: 2, wateredDay: today - 2,
              note: "Water from below so the leaves stay dry."),
        Plant("plant-fern", "Boston fern", room: "Bathroom", every: 3, wateredDay: today - 1,
              note: "Mist on dry days."),
        Plant("plant-snake", "Snake plant", room: "Bedroom", every: 14, wateredDay: today - 3,
              note: "Hardly needs anything. Don't overwater."),
        Plant("plant-pothos", "Golden pothos", room: "Office", every: 7, wateredDay: today),
    ]

    /// A name and note too long for one line: every screen decides to wrap them.
    static let longName = Plant(
        "plant-long", "Variegated fiddle-leaf fig from Grandma's old flat", room: "Hallway by the north window",
        every: 10, wateredDay: today - 4,
        note: "Turn it a quarter each week so it grows straight, and keep it out of the draught from the front door in winter."
    )

    /// More plants than a screen holds.
    static let many: [Plant] = sample + [
        ("Peace lily", "Living room", 5), ("Aloe vera", "Kitchen window", 21), ("ZZ plant", "Office", 14),
        ("Calathea", "Bedroom", 4), ("String of pearls", "Balcony", 10), ("Rubber plant", "Hallway", 9),
        ("Spider plant", "Bathroom", 6), ("Rosemary", "Balcony", 3), ("Jade plant", "Office", 18),
        ("Bird of paradise", "Living room", 8),
    ].enumerated().map {
        Plant("plant-\($0.offset + 6)", $0.element.0, room: $0.element.1, every: $0.element.2,
              wateredDay: today - ($0.offset * 2 % 11))
    }

    /// What the add-plant scenario types.
    static let added = PlantDraft(name: "Olive tree", room: "Balcony", interval: 10, note: "Bring inside before the first frost.")
    /// What reading the saved plants says when it fails.
    static let failure = "Your plants couldn’t be read from this device. Try again."
}

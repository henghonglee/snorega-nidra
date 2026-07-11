import Foundation

/// One narrated line and the silence that follows it.
struct NidraLine {
    let text: String
    let pauseAfter: TimeInterval
}

/// A complete ~25-minute Yoga Nidra: settling, sankalpa, rotation of
/// consciousness (61-point body scan condensed), breath awareness, opposite
/// sensations, and return — paced by long silences that lengthen as the
/// practice deepens.
enum NidraScript {
    static let lines: [NidraLine] = [
        NidraLine(text: "Welcome. Lie down on your back and let your body settle into the bed.", pauseAfter: 8),
        NidraLine(text: "Let your feet fall apart. Rest your arms a little away from your body, palms facing up.", pauseAfter: 10),
        NidraLine(text: "Close your eyes, and keep them gently closed for the whole practice.", pauseAfter: 10),
        NidraLine(text: "This is yoga nidra. There is nothing to do. Nothing to achieve. Only listen, and rest.", pauseAfter: 12),
        NidraLine(text: "Become aware of the sounds around you. The farthest sound. Now a nearer sound. Now the sound of my voice.", pauseAfter: 14),
        NidraLine(text: "Feel the whole body lying on the bed. The whole body, heavy, and still.", pauseAfter: 14),
        NidraLine(text: "Say silently to yourself: I am aware. I am at ease. I am falling into rest.", pauseAfter: 16),

        NidraLine(text: "Now bring to mind a short, positive resolve. Your sankalpa. Repeat it silently three times, with feeling.", pauseAfter: 25),

        NidraLine(text: "We will now move awareness through the body. Do not move. Simply feel each part as it is named.", pauseAfter: 10),
        NidraLine(text: "The right hand thumb. Second finger. Third finger. Fourth finger. Fifth finger. The palm of the hand.", pauseAfter: 10),
        NidraLine(text: "The back of the hand. The wrist. The forearm. The elbow. The upper arm. The shoulder.", pauseAfter: 10),
        NidraLine(text: "The armpit. The right side of the waist. The right hip. The right thigh. The kneecap. The calf.", pauseAfter: 10),
        NidraLine(text: "The ankle. The heel. The sole of the foot. The top of the foot. The right big toe, and each toe in turn.", pauseAfter: 14),
        NidraLine(text: "Now the left hand thumb. Second finger. Third finger. Fourth finger. Fifth finger. The palm.", pauseAfter: 10),
        NidraLine(text: "The back of the hand. The wrist. The forearm. The elbow. The upper arm. The shoulder.", pauseAfter: 10),
        NidraLine(text: "The armpit. The left side of the waist. The left hip. The thigh. The kneecap. The calf.", pauseAfter: 10),
        NidraLine(text: "The ankle. The heel. The sole. The top of the foot. The left big toe, and each toe in turn.", pauseAfter: 14),
        NidraLine(text: "Now the back of the body. The right shoulder blade. The left shoulder blade. The whole spine, vertebra by vertebra.", pauseAfter: 12),
        NidraLine(text: "The lower back. The whole back of the body resting against the bed.", pauseAfter: 12),
        NidraLine(text: "The crown of the head. The forehead. The right eyebrow. The left eyebrow. The space between the eyebrows.", pauseAfter: 10),
        NidraLine(text: "The right eye. The left eye. The right ear. The left ear. The right cheek. The left cheek.", pauseAfter: 10),
        NidraLine(text: "The nose. The tip of the nose. The upper lip. The lower lip. The chin. The jaw, soft and loose.", pauseAfter: 12),
        NidraLine(text: "The throat. The chest. The abdomen, rising and falling. The whole front of the body.", pauseAfter: 14),
        NidraLine(text: "The whole right side of the body. The whole left side of the body. The whole body together.", pauseAfter: 16),
        NidraLine(text: "The whole body. The whole body. Aware of the whole body, lying in stillness.", pauseAfter: 20),

        NidraLine(text: "Now become aware of the breath. The cool air entering the nostrils. The warm air leaving.", pauseAfter: 14),
        NidraLine(text: "Begin to count the breaths backward from twenty-seven. Each exhale, one number down.", pauseAfter: 10),
        NidraLine(text: "Twenty-seven, breathing in, breathing out. Twenty-six. Twenty-five. If you lose count, gently begin again.", pauseAfter: 40),
        NidraLine(text: "The breath flows by itself now. Long, slow waves. You do not breathe; you are breathed.", pauseAfter: 30),

        NidraLine(text: "Invite a feeling of heaviness. The body impossibly heavy, sinking into the bed like a stone into sand.", pauseAfter: 20),
        NidraLine(text: "And now lightness. The body light as sea-foam, floating on slow, dark water.", pauseAfter: 20),
        NidraLine(text: "Warmth now. A gentle warmth spreading through the chest, the belly, the hands.", pauseAfter: 20),
        NidraLine(text: "And coolness. A cool evening breeze across the forehead.", pauseAfter: 20),

        NidraLine(text: "Imagine now a quiet shore at night. Deep blue waves arriving, one after another, unhurried.", pauseAfter: 18),
        NidraLine(text: "Each wave that arrives brings rest. Each wave that leaves carries something you no longer need.", pauseAfter: 22),
        NidraLine(text: "A violet sky. A slow tide. Nowhere to be. Nothing left undone.", pauseAfter: 25),

        NidraLine(text: "Remember your sankalpa. Repeat it once more, silently, with quiet certainty.", pauseAfter: 20),

        NidraLine(text: "Now let even my voice become distant, like a sound from another room.", pauseAfter: 18),
        NidraLine(text: "There is nothing more to listen for. The waves will continue without you.", pauseAfter: 20),
        NidraLine(text: "Rest now. Sleep when sleep arrives. You are safe, and the morning will come softly.", pauseAfter: 30),
    ]

    /// Total scripted duration including pauses, assuming ~3.5 s per line of speech.
    static var approximateDuration: TimeInterval {
        lines.reduce(0) { $0 + $1.pauseAfter + 3.5 }
    }
}

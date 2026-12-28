import Foundation

/// Adaptive bot difficulty aimed below the player so wins feel common.
enum BotDifficultyStore {
    private static let ratingKey = "botDifficultyRating"
    private static let placesKey = "botDifficultyRecentPlaces"
    private static let leadsKey = "botDifficultyRecentLeads"
    private static let historyLimit = 5
    /// Keep bots clearly under a strong player.
    private static let maxRating: Float = 0.36

    /// 0 = easier bots, `maxRating` = still a notch under a strong player.
    static var rating: Float {
        get {
            if UserDefaults.standard.object(forKey: ratingKey) == nil {
                return 0.12
            }
            return min(maxRating, max(0, UserDefaults.standard.float(forKey: ratingKey)))
        }
        set {
            UserDefaults.standard.set(min(maxRating, max(0, newValue)), forKey: ratingKey)
        }
    }

    /// Call when a race ends. `leadMeters` is player Z minus the best rival Z
    /// (positive = ahead of the pack, negative = behind the leader).
    static func recordResult(place: Int, leadMeters: Float) {
        var places = recentPlaces()
        var leads = recentLeads()
        places.append(place)
        leads.append(leadMeters)
        if places.count > historyLimit {
            places.removeFirst(places.count - historyLimit)
            leads.removeFirst(leads.count - historyLimit)
        }
        savePlaces(places)
        saveLeads(leads)

        let avgPlace = Float(places.reduce(0, +)) / Float(places.count)
        let avgLead = leads.reduce(0, +) / Float(leads.count)

        // Aim for frequent 1st — top-3 still natural, 4th+ eases bots hard.
        let desiredPlace: Float = 1.35
        let placeError = avgPlace - desiredPlace
        // Positive placeError (finishing 4th/5th) → drop bots hard.
        // Negative placeError (always 1st) → raise bots gently, and stay capped.
        var target = rating
        if placeError > 0 {
            target -= placeError * 0.28
        } else {
            target -= placeError * 0.05
        }

        // Big leads only nudge difficulty up a little; falling behind eases more.
        if avgLead > 120 {
            target += min(0.035, (avgLead - 120) / 1000)
        } else if avgLead < -20 {
            target += max(-0.16, avgLead / 220)
        }

        // This race: leave top 3 → ease up; win by a lot → tiny bump only.
        if place >= 4 {
            target -= 0.10 + Float(place - 3) * 0.035
        } else if place == 1, leadMeters > 140 {
            target += 0.015
        } else if place == 1 {
            target += 0.006
        } else if place == 2 {
            target -= 0.005
        } else if place == 3 {
            target -= 0.02
        }

        // Stay a step under the player — never full equalizer strength.
        target = min(maxRating, max(0, target - 0.06))

        var next = rating
        next += (target - next) * 0.5
        rating = next
    }

    /// Per-bot tuning for the upcoming race — softer than a matched rival.
    static func profile(botIndex: Int) -> BotDifficultyProfile {
        let t = rating
        let skillBases: [Float] = [0.48, 0.52, 0.46, 0.54]
        let speedBases: [Float] = [0.78, 0.80, 0.77, 0.81]
        let i = min(max(botIndex, 0), 3)

        // Cap skill/speed under what a "fair mirror" of the player would be.
        let skill = min(0.70, max(0.38, skillBases[i] + t * 0.14))
        let speed = min(0.88, speedBases[i] + t * 0.08)
        // Mild catch-up so the pack stays visible without rubber-banding hard.
        let catchUp = 0.035 + (1 - t) * 0.08
        return BotDifficultyProfile(skill: skill, speedMultiplier: speed, catchUpStrength: catchUp)
    }

    private static func recentPlaces() -> [Int] {
        UserDefaults.standard.array(forKey: placesKey) as? [Int] ?? []
    }

    private static func recentLeads() -> [Float] {
        (UserDefaults.standard.array(forKey: leadsKey) as? [Double])?.map(Float.init) ?? []
    }

    private static func savePlaces(_ places: [Int]) {
        UserDefaults.standard.set(places, forKey: placesKey)
    }

    private static func saveLeads(_ leads: [Float]) {
        UserDefaults.standard.set(leads.map(Double.init), forKey: leadsKey)
    }
}

struct BotDifficultyProfile {
    let skill: Float
    let speedMultiplier: Float
    let catchUpStrength: Float
}

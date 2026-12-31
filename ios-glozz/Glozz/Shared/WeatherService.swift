import Foundation
import UserNotifications

/// Real weather for Paris from Open-Meteo (no key). Rain and pollen lower the Glow Score faster.
enum WeatherService {
    private struct Response: Decodable {
        struct Daily: Decodable {
            let time: [String]
            let precipitation_sum: [Double?]
        }
        let daily: Daily
    }

    static func refresh(_ store: AppStore) async {
        let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=48.8566&longitude=2.3522&daily=precipitation_sum&past_days=3&forecast_days=2&timezone=Europe%2FParis")!
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let r = try? JSONDecoder().decode(Response.self, from: data) else { return }
        let values = r.daily.precipitation_sum.map { $0 ?? 0 }
        // past_days=3 → indices 0...2 are the last 3 days, 3 is today, 4 tomorrow.
        let past = values.prefix(4).reduce(0, +)
        let tomorrow = values.count > 4 ? values[4] : 0
        store.weatherPenalty = min(15, past * 1.2)
        if tomorrow >= 2 {
            store.weatherSummary = "Pluie prévue demain (\(Int(tomorrow.rounded())) mm) : idéal pour réserver juste après."
        } else if past >= 2 {
            store.weatherSummary = "\(Int(past.rounded())) mm de pluie ces derniers jours à Paris : votre Glow Score baisse plus vite."
        } else {
            store.weatherSummary = "Temps sec à Paris : parfait pour une protection ou un lavage sans eau."
        }
    }
}

/// Local notifications: permission asked after the first booking, Glow Score reminder under 60.
enum Notifications {
    static func requestAfterFirstBooking(_ store: AppStore) {
        guard !store.growth.notificationsAsked else { return }
        store.growth.notificationsAsked = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func scheduleGlowReminders(_ store: AppStore) {
        guard let client = store.currentClient else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: client.vehicles.map { "glow-\($0.id)" })
        for v in client.vehicles {
            let score = store.glowScore(v)
            // Days until the score drops under 60 at ~1.2 point per day.
            let days = score < 60 ? 0.05 : Double(score - 59) / 1.2
            let content = UNMutableNotificationContent()
            content.title = "Votre \(v.name) perd son éclat"
            content.body = "Glow Score sous 60. Un lavage sans eau, là où elle est garée ?"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, days * 86_400), repeats: false)
            center.add(UNNotificationRequest(identifier: "glow-\(v.id)", content: content, trigger: trigger))
        }
    }
}

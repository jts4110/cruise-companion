import Foundation

// Turns Open-Meteo's weather codes and numbers into text and an SF Symbol
extension DailyForecast {
    var conditionText: String {
        switch conditionCode {
        case 0: return "Clear sky"
        case 1: return "Mostly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51...57: return "Drizzle"
        case 61...67: return "Rain"
        case 71...77: return "Snow"
        case 80...82: return "Rain showers"
        case 85, 86: return "Snow showers"
        case 95...99: return "Thunderstorms"
        default: return "Unknown conditions"
        }
    }

    var conditionSymbol: String {
        switch conditionCode {
        case 0, 1: return "sun.max"
        case 2: return "cloud.sun"
        case 3: return "cloud"
        case 45, 48: return "cloud.fog"
        case 51...57: return "cloud.drizzle"
        case 61...67: return "cloud.rain"
        case 71...77, 85, 86: return "cloud.snow"
        case 80...82: return "cloud.heavyrain"
        case 95...99: return "cloud.bolt.rain"
        default: return "questionmark.circle"
        }
    }

    // Whole degrees, so the views never do math inside a string
    private var roundedHigh: Int { Int(highF.rounded()) }
    private var roundedLow: Int { Int(lowF.rounded()) }

    var temperatureSummary: String {
        "High \(roundedHigh)° / Low \(roundedLow)°F"
    }

    var rainSummary: String {
        "\(rainChance)% chance of rain"
    }

    var accessibilityDescription: String {
        let temperatures = "High \(roundedHigh) degrees, low \(roundedLow) degrees Fahrenheit."
        return "Forecast: \(conditionText). \(temperatures) \(rainChance) percent chance of rain."
    }
}

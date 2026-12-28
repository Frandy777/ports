import SwiftUI

/// Groups listening processes into the three panel sections:
/// development servers, local infrastructure/inference services, and AI agents.
enum ServerCategory: String, CaseIterable, Hashable, Sendable {
    case devServer = "dev"
    case service = "service"
    case agent = "agent"

    var title: String {
        switch self {
        case .devServer: "Dev Server"
        case .service: "Services"
        case .agent: "Agent"
        }
    }
}

/// A development stack that `Ports` knows how to recognise and label.
///
/// Frameworks with a bundled vector logo expose an `assetName`; everything else
/// falls back to a tinted monogram chip so every row still reads as a unit.
enum Framework: String, CaseIterable, Sendable {
    // JavaScript / TypeScript
    case nextjs, vite, tanstack, astro, nuxt, remix, sveltekit, angular, storybook, webpack, nest, express
    case bun, deno, node
    // Python
    case fastapi, django, flask, gunicorn, python
    // Ruby / PHP / JVM
    case rails, laravel, spring
    // Go / Rust
    case gin, echo, fiber, go, rust
    // Infrastructure & local inference services
    case docker, postgres, mysql, redis, mongo, omlx, unsloth
    // AI coding agents
    case codex, antigravity
    case unknown

    var category: ServerCategory {
        switch self {
        case .docker, .postgres, .mysql, .redis, .mongo, .omlx, .unsloth:
            .service
        case .codex, .antigravity:
            .agent
        default:
            .devServer
        }
    }

    var displayName: String {
        switch self {
        case .nextjs: "Next.js"
        case .vite: "Vite"
        case .tanstack: "TanStack"
        case .astro: "Astro"
        case .nuxt: "Nuxt"
        case .remix: "Remix"
        case .sveltekit: "SvelteKit"
        case .angular: "Angular"
        case .storybook: "Storybook"
        case .webpack: "webpack"
        case .nest: "NestJS"
        case .express: "Express"
        case .bun: "Bun"
        case .deno: "Deno"
        case .node: "Node"
        case .fastapi: "FastAPI"
        case .django: "Django"
        case .flask: "Flask"
        case .gunicorn: "Gunicorn"
        case .python: "Python"
        case .rails: "Rails"
        case .laravel: "Laravel"
        case .spring: "Spring Boot"
        case .gin: "Gin"
        case .echo: "Echo"
        case .fiber: "Fiber"
        case .go: "Go"
        case .rust: "Rust"
        case .docker: "Docker"
        case .postgres: "PostgreSQL"
        case .mysql: "MySQL"
        case .redis: "Redis"
        case .mongo: "MongoDB"
        case .omlx: "oMLX"
        case .unsloth: "Unsloth"
        case .codex: "Codex"
        case .antigravity: "Antigravity"
        case .unknown: "Server"
        }
    }

    /// Name of the vector image compiled into `Assets.car`, when we ship a logo.
    ///
    /// The name matches the case unless the artwork ships under the product's
    /// full name — the process is `postgres`, the logo is PostgreSQL's.
    var assetName: String? {
        switch self {
        case .nextjs, .vite, .tanstack, .astro, .fastapi, .gin, .omlx, .unsloth, .antigravity: rawValue
        case .postgres: "postgresql"
        case .codex: "openai"
        default: nil
        }
    }

    /// Used instead of a monogram when even the framework is a guess.
    var symbolName: String? {
        self == .unknown ? "terminal" : nil
    }

    /// Letters drawn in the chip when there is no bundled logo.
    var monogram: String {
        switch self {
        case .nuxt: "N"
        case .remix: "R"
        case .sveltekit: "S"
        case .angular: "A"
        case .storybook: "SB"
        case .webpack: "W"
        case .nest: "Ne"
        case .express: "Ex"
        case .bun: "B"
        case .deno: "D"
        case .node: "JS"
        case .django: "Dj"
        case .flask: "Fl"
        case .gunicorn: "G"
        case .python: "Py"
        case .rails: "Ra"
        case .laravel: "L"
        case .spring: "Sp"
        case .echo: "E"
        case .fiber: "Fi"
        case .go: "Go"
        case .rust: "Rs"
        case .docker: "Dk"
        case .mysql: "My"
        case .redis: "Rd"
        case .mongo: "Mg"
        default: "•"
        }
    }

    /// Brand colour as a packed RGB value, so both the chip fill and the ink
    /// on top of it can be derived from one number.
    var brand: UInt32 {
        switch self {
        case .nextjs: 0x000000
        case .vite: 0x863BFF
        case .tanstack: 0xFF6B6B
        case .astro: 0xFF5D01
        case .nuxt: 0x00C87A
        case .remix: 0x3992FF
        case .sveltekit: 0xFF3E00
        case .angular: 0xE23237
        case .storybook: 0xFF4785
        case .webpack: 0x4A90D9
        case .nest: 0xE0234E
        case .express: 0x7D8590
        case .bun: 0xD4A056
        case .deno: 0x3FB950
        case .node: 0x5FA04E
        case .fastapi: 0x009688
        case .django: 0x2FA36B
        case .flask: 0x8B949E
        case .gunicorn: 0x499848
        case .python: 0x3776AB
        case .rails: 0xD30001
        case .laravel: 0xFF2D20
        case .spring: 0x6DB33F
        case .gin: 0x00A29C
        case .echo: 0x00B5AD
        case .fiber: 0x00AEEF
        case .go: 0x00ADD8
        case .rust: 0xCE7A42
        case .docker: 0x2496ED
        case .postgres: 0x4A7DBE
        case .mysql: 0x4479A1
        case .redis: 0xFF4438
        case .mongo: 0x47A248
        case .omlx: 0x000000
        case .unsloth: 0x16B88A
        case .codex: 0x000000
        case .antigravity: 0x3186FF
        case .unknown: 0x8B949E
        }
    }

    /// Brand colour, used for the chip fill.
    var tint: Color { Color(hex: brand) }

    /// Monogram chips are drawn the way app icons are: the brand colour fills
    /// the tile and the letters sit on top. Black or white is chosen by the
    /// fill's luminance, which keeps every mark above the 4.5:1 the HIG asks
    /// for without hand-tuning thirty colours.
    var ink: Color {
        Color.relativeLuminance(of: brand) > 0.18 ? .black : .white
    }

    /// Some logos are drawn for a specific backdrop: the Next.js mark is black,
    /// Astro's is white. Giving those two a fixed plate keeps them legible in
    /// both appearances, the way their own brand guidelines present them.
    /// Marks that carry their own keyline — PostgreSQL's elephant — do not
    /// need one and stay on the adaptive plate with the rest.
    var logoBackdrop: Color? {
        switch self {
        case .nextjs, .codex, .omlx: Color(hex: 0xFAFAFA)
        case .astro: Color(hex: 0x17191E)
        default: nil
        }
    }
}

extension Color {
    /// WCAG relative luminance, the basis for every contrast ratio.
    static func relativeLuminance(of hex: UInt32) -> Double {
        func channel(_ raw: UInt32) -> Double {
            let value = Double(raw) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel((hex >> 16) & 0xFF)
            + 0.7152 * channel((hex >> 8) & 0xFF)
            + 0.0722 * channel(hex & 0xFF)
    }

    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

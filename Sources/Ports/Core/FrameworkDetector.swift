import Foundation

/// Turns a process (argv + working directory) into a `Framework`.
///
/// The command line is the strongest signal, so it is consulted first; project
/// files in the working directory resolve the cases where the argv is just
/// `node server.js` or a Go binary in a temp directory.
enum FrameworkDetector {

    // MARK: - Public entry point

    static func detect(command: String, workingDirectory: String?) -> Framework {
        let haystack = command.lowercased()

        if let agent = matchAgent(haystack) { return agent }
        if let match = matchCommandLine(haystack) { return match }
        if let directory = workingDirectory, let match = ProjectIndex.shared.framework(at: directory) { return match }
        return matchRuntime(haystack)
    }

    // MARK: - AI coding agents

    /// Checked ahead of both `commandRules` and `ProjectIndex` so an agent
    /// running inside a Vite/TanStack workspace is never mistaken for the
    /// project's own dev server.
    private static func matchAgent(_ haystack: String) -> Framework? {
        let executable = haystack.split(separator: " ", maxSplits: 1).first.map(String.init) ?? haystack
        let name = (executable as NSString).lastPathComponent

        if name == "codex" || name.hasPrefix("codex-")
            || haystack.contains("@openai/codex")
            || haystack.contains("/codex ")
            || haystack.contains("/codex\"")
            || haystack.contains("codex-cli") {
            return .codex
        }

        if name == "agy" || name == "antigravity" || name.hasPrefix("antigravity-")
            || haystack.contains("/agy ")
            || haystack.contains("/agy\"")
            || haystack.contains("antigravity") {
            return .antigravity
        }

        return nil
    }

    // MARK: - argv patterns

    /// Ordered most-specific first: `next-server` must win over plain `node`.
    private static let commandRules: [(Framework, [String])] = [
        (.nextjs,     ["next-server", "next-router-worker", "node_modules/next/", "/.bin/next ", "/.bin/next\"", "/next/dist/bin/next"]),
        (.tanstack,   ["@tanstack/", "tanstack-start", "/.bin/tanstack"]),
        (.astro,      ["/.bin/astro", "node_modules/astro/", "astro/dist/cli"]),
        (.nuxt,       ["/.bin/nuxt", "nuxt/bin/nuxt", "/.bin/nuxi", "nuxi dev", "nuxi preview"]),
        (.sveltekit,  ["svelte-kit", "@sveltejs/kit"]),
        (.remix,      ["remix-serve", "@remix-run/"]),
        (.angular,    ["@angular/cli", "/.bin/ng ", "ng serve"]),
        (.storybook,  ["storybook"]),
        (.nest,       ["@nestjs/", "/.bin/nest ", "nest start"]),
        (.webpack,    ["webpack-dev-server", "webpack serve", "react-scripts"]),
        (.vite,       ["/.bin/vite", "node_modules/vite/bin", "vite/dist/node", "vite dev", "vite serve"]),
        (.fastapi,    ["uvicorn", "fastapi", "hypercorn"]),
        (.django,     ["manage.py runserver", "django-admin", "daphne"]),
        (.flask,      ["flask run", "flask --app", "/.bin/flask", "/bin/flask"]),
        (.gunicorn,   ["gunicorn"]),
        (.rails,      ["bin/rails", "rails server", "rackup", "puma"]),
        (.laravel,    ["artisan serve"]),
        (.spring,     ["spring-boot", "org.springframework"]),
        (.docker,     ["com.docker", "docker-proxy", "vpnkit", "orbstack"]),
        (.postgres,   ["/postgres", "postmaster"]),
        (.mysql,      ["mysqld"]),
        (.redis,      ["redis-server"]),
        (.mongo,      ["mongod"]),
        (.omlx,       ["omlx-server", "omlx_server", "omlx serve", "/omlx ", "/omlx\""]),
        (.unsloth,    ["unsloth_studio", "unsloth studio", "/.unsloth/", "/unsloth "]),
    ]

    private static func matchCommandLine(_ haystack: String) -> Framework? {
        // `vitest` and `next` both appear inside unrelated paths often enough to
        // be worth one explicit veto.
        let isTestRunner = haystack.contains("vitest") || haystack.contains("jest")

        for (framework, needles) in commandRules {
            guard needles.contains(where: { haystack.contains($0) }) else { continue }
            if framework == .vite && isTestRunner { continue }
            return framework
        }
        return nil
    }

    // MARK: - Runtime fallback

    private static func matchRuntime(_ haystack: String) -> Framework {
        let executable = (haystack.split(separator: " ", maxSplits: 1).first.map(String.init) ?? haystack)
        let name = (executable as NSString).lastPathComponent

        if name == "bun" || name.hasPrefix("bun-") { return .bun }
        if name == "deno" { return .deno }
        if name == "node" || name.hasPrefix("node") { return .node }
        if name.hasPrefix("python") { return .python }
        if name == "ruby" { return .rails }
        if name == "php" { return .laravel }
        if haystack.contains("/target/debug/") || haystack.contains("/target/release/") || name == "cargo" { return .rust }
        if haystack.contains("/var/folders/") && haystack.contains("/exe/") { return .go }
        return .unknown
    }
}

// MARK: - Project files

/// Caches what we learn from a project directory, keyed by path and invalidated
/// when the directory's modification date changes. Scanning happens on a
/// background queue every few seconds, so re-reading `package.json` each time
/// would be wasteful.
final class ProjectIndex: @unchecked Sendable {
    static let shared = ProjectIndex()

    private struct Entry {
        var modified: Date?
        var framework: Framework?
    }

    private let lock = NSLock()
    private var cache: [String: Entry] = [:]

    func framework(at directory: String) -> Framework? {
        let modified = (try? FileManager.default.attributesOfItem(atPath: directory)[.modificationDate] as? Date) ?? nil

        lock.lock()
        if let cached = cache[directory], cached.modified == modified {
            lock.unlock()
            return cached.framework
        }
        lock.unlock()

        let resolved = inspect(directory)

        lock.lock()
        cache[directory] = Entry(modified: modified, framework: resolved)
        lock.unlock()
        return resolved
    }

    // MARK: -

    private func inspect(_ directory: String) -> Framework? {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
        let names = Set(files)

        if let match = frameworkFromConfigFiles(names) { return match }
        if names.contains("package.json"), let match = frameworkFromPackageJSON(directory) { return match }
        if names.contains("go.mod"), let match = frameworkFromGoMod(directory) { return match }
        if names.contains("Gemfile") { return .rails }
        if names.contains("artisan") { return .laravel }
        if names.contains("manage.py") { return .django }
        if names.contains("Cargo.toml") { return .rust }
        if names.contains("pyproject.toml") || names.contains("requirements.txt") { return .python }
        return nil
    }

    private func frameworkFromConfigFiles(_ names: Set<String>) -> Framework? {
        let rules: [(Framework, [String])] = [
            (.nextjs, ["next.config.js", "next.config.ts", "next.config.mjs", "next.config.cjs"]),
            (.astro, ["astro.config.mjs", "astro.config.ts", "astro.config.js"]),
            (.nuxt, ["nuxt.config.ts", "nuxt.config.js", "nuxt.config.mjs"]),
            (.sveltekit, ["svelte.config.js", "svelte.config.ts"]),
            (.angular, ["angular.json"]),
            (.nest, ["nest-cli.json"]),
            (.laravel, ["artisan"]),
        ]
        for (framework, candidates) in rules where candidates.contains(where: names.contains) {
            return framework
        }
        return nil
    }

    /// Dependency names are enough — we never need to parse the whole manifest.
    private func frameworkFromPackageJSON(_ directory: String) -> Framework? {
        let path = (directory as NSString).appendingPathComponent("package.json")
        guard let data = FileManager.default.contents(atPath: path), data.count < 512_000,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }

        var dependencies: Set<String> = []
        for key in ["dependencies", "devDependencies"] {
            if let group = object[key] as? [String: Any] { dependencies.formUnion(group.keys) }
        }

        let rules: [(Framework, [String])] = [
            (.nextjs, ["next"]),
            (.tanstack, ["@tanstack/react-start", "@tanstack/start", "@tanstack/solid-start", "@tanstack/router-plugin"]),
            (.astro, ["astro"]),
            (.nuxt, ["nuxt"]),
            (.sveltekit, ["@sveltejs/kit"]),
            (.remix, ["@remix-run/dev", "@remix-run/serve"]),
            (.angular, ["@angular/core"]),
            (.nest, ["@nestjs/core"]),
            (.vite, ["vite"]),
            (.express, ["express", "fastify", "koa", "hono"]),
        ]
        for (framework, candidates) in rules where candidates.contains(where: dependencies.contains) {
            return framework
        }
        return nil
    }

    private func frameworkFromGoMod(_ directory: String) -> Framework? {
        let path = (directory as NSString).appendingPathComponent("go.mod")
        guard let data = FileManager.default.contents(atPath: path), data.count < 512_000 else { return .go }
        let contents = String(decoding: data, as: UTF8.self)

        if contents.contains("gin-gonic/gin") { return .gin }
        if contents.contains("labstack/echo") { return .echo }
        if contents.contains("gofiber/fiber") { return .fiber }
        return .go
    }
}

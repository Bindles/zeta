# Project map and archive

This is the full map behind my [profile README](README.md): every Rust port,
earlier app, game, site, learning project and fork I keep public. Start with the
profile for the strongest work.

Backend and developer tools, mostly Ruby/Rails and Rust. I also build games and
game tools, and I contribute fixes to open-source libraries I use.

The **#rustports** set turns Rails gems and Python packages into small Rust
crates. It is mapped below and tagged on GitHub.

**Email** bindlez@gmail.com · **LinkedIn** [in/bindles](https://linkedin.com/in/bindles/) ·
**Portfolio** [bindles.github.io](https://bindles.github.io/) ·
**Projects site** [bindlez.github.io](https://bindlez.github.io/) ·
**Profile** [github.com/Bindles](https://github.com/Bindles)

## Map

**[Iron × Codefield](https://bindles.github.io/iron-core/)** · [Try a Ruby edit](https://bindles.github.io/iron-core/#demo) · [Specification](https://bindles.github.io/iron-core/#spec) · [Build journal](https://bindles.github.io/iron-core/#journal) · [Source and local tests](https://github.com/Bindles/iron/tree/codex/iron-core/tools/iron-core)

My current experiment connects a visual programming workspace to Iron. A small Ruby method can drive a [scene](https://bindles.github.io/iron-core/#demo-7), become editable [UP Lang](https://github.com/Bindles/iron/blob/codex/iron-core/tools/iron-core/UP.md) and compile into a reloadable Rust handler. The public board separates verified experiments from open research.

[Start here](#start-here) · [Bufferx](#bufferx) · [Rust ports](#rust-ports-rustports) ·
[Websites and writing](#websites-and-writing) ·
[Skills](#skills) ·
[Contribution record](#contribution-record) ·
[Apps and tools (Bindles)](#apps-and-tools-bindles-account) ·
[Apps and tools (bindlez)](#apps-and-tools-bindlez-account) ·
[Games](#games-and-game-tools) · [Learning](#learning-and-practice) ·
[Engineering checks](#engineering-checks) · [Earlier work](#earlier-work-2023-to-2025)

## Start here

Four public projects that show what I do. Each one has a README you can read
in a minute, a way to run it, and tests.

| Project | What it is | Stack |
|---|---|---|
| **[iron](https://github.com/Bindles/iron)** | A web framework that takes Rails' conventions to Rust: `resources` routing, controllers with filters, an ActiveRecord-shaped ORM, migrations, ERB views, sessions and CSRF. A demo blog app runs with `cargo run -p blog`. Tests and doc examples cover the framework, ORM, auth, jobs and admin (the README records 3,971 tests and doc examples in 145 suites on 2026-12-14). | Rust, tokio, axum |
| **[ironauth](https://github.com/Bindles/ironauth)** | Devise-shaped authentication for Go's `net/http`: Argon2id passwords, sessions, CSRF, password recovery, lockout, remember-me, magic links and two-factor. | Go |
| **[zeta](https://github.com/Bindles/zeta)** | The oh-my-zsh of PowerShell: 6 themes, 10 plugins, 20 prompt segments, a frecency `z` jump, a Git Bash handoff and a Windows Terminal profile. A prompt takes 2.05 ms on PowerShell 7. | PowerShell, Rust |
| **[knuth-eye](https://github.com/Bindles/knuth-eye)** | A CPU profile atlas: find the critical 3% of slow code, see the 97% coverage set, inspect hot lines and save a reproducible report bundle. [Live demo](https://knuth-eye-x8hmgc.freebuff.site/demo/). | JavaScript |

Not public yet, in progress: **lyra-voice** (a voice SDK: push-to-talk, wake word,
command routing, dictation), **brain** (one local gateway in front of several
model providers), **rapidhub** (a Fortnite UEFN island in Verse) and **coderX**
(the Codefield coding workspace and the voice coding roadmap).

## Bufferx

**[Bufferx live site](https://buffer.freebuff.site)** · [Launch note](https://bindles.github.io/bufferx.html)

A local-first control room for Freebuff work across your own accounts and PCs. It runs one real Freebuff copy per profile, opens on a calm Home screen with big plain buttons, and uses Drive lanes to steer accounts on this PC and every paired PC. Network pairs home PCs and moves clipboard text and files; Work runs human-confirmed jobs; Recap keeps a journal; Fleet shows live stats. It uses the official Freebuff apps only: a human starts every session and types every prompt. Windows and Linux build; source stays private during the preview.

## Rust ports (#rustports)

Tag: `#rustports`. This section belongs to the map (`bindles#map`). Rails and
Python shapes, rebuilt as small Rust crates, with a README, MIT license, tests,
CI, a full docs guide, a how-and-why post and a map entry. Each crate is a standalone repository.

Site: <https://bindles-rust-ports-7k5h3q.freebuff.site> · [port map](https://bindles-rust-ports-7k5h3q.freebuff.site/map) ·
[unified catalog](https://bindles-rust-ports-7k5h3q.freebuff.site/catalog) ·
[catalog Markdown](https://github.com/Bindles/rails-ports/blob/main/docs/PORT_CATALOG.md) ·
[docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/) · [blog](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/) · [Bindles map](https://bindles-rust-ports-7k5h3q.freebuff.site/map).

The next wave plan (JavaScript ecosystem, 20 candidates with free crate names): [TOP20-JS.md](https://github.com/Bindles/rust-ports/blob/main/TOP20-JS.md). The 2026-12-17 live-site audit of the 20 Rails crates (all external links HTTP 200, map and docs-index fixes, original-gem links, test summaries and post copy) is recorded in [TOP20.md](https://github.com/Bindles/rust-ports/blob/main/TOP20.md).

### Earlier ports

| Project | Version | What it is | Links |
|---|---|---|---|
| [active-job](https://github.com/Bindles/active-job) | 0.1.0 | ActiveJob-shaped jobs on Sidekiq's Redis wire format: retries, a dead set and a dashboard. | [README](https://github.com/Bindles/active-job#readme) · [guide](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/active-job) · [overview](https://bindles-rust-ports-7k5h3q.freebuff.site/active-job) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/sidekiq-wire-format) |
| [fictory](https://github.com/Bindles/fictory) | 0.1.0 | FactoryBot, fixtures and faker for Rust: typed factories, TOML fixtures and deterministic fake values. | [README](https://github.com/Bindles/fictory#readme) · [guide](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/fictory) · [overview](https://bindles-rust-ports-7k5h3q.freebuff.site/fictory) |
| [inbound-email](https://github.com/Bindles/inbound-email) | 0.1.0 | Action Mailbox-shaped inbound mail webhooks, MIME parsing, address routes and storage. | [README](https://github.com/Bindles/inbound-email#readme) · [guide](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/inbound-email) · [overview](https://bindles-rust-ports-7k5h3q.freebuff.site/inbound-email) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/webhook-to-inbox) |
| [iron](https://github.com/Bindles/iron) | 0.1.0 | Rails-shaped web framework on tokio and axum: resources routing, controllers, an ORM, migrations, ERB views, sessions, CSRF, auth, jobs, caching and admin. | [README](https://github.com/Bindles/iron#readme) · [guide](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/iron) · [overview](https://iron.freebuff.site) |
| [ironauth](https://github.com/Bindles/ironauth) | v0.2.2 | Devise-shaped authentication layer for Go's net/http: registration, Argon2id passwords, sessions, CSRF, recovery, 2FA, API tokens and optional Google auth. | [README](https://github.com/Bindles/ironauth#readme) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/go-auth-port) |
| [toggles](https://github.com/Bindles/toggles) | 0.2.0 | Flipper-shaped feature flags with boolean, actor and percentage gates and pluggable stores. | [README](https://github.com/Bindles/toggles#readme) · [guide](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/toggles) · [overview](https://bindles-rust-ports-7k5h3q.freebuff.site/toggles) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/flags-without-a-service) |
| [rust-ports](https://github.com/Bindles/rust-ports) | — | The site: landing page, port map, 111 guides, 112 posts, tests and CI. | [live site](https://bindles-rust-ports-7k5h3q.freebuff.site) · [map](https://bindles-rust-ports-7k5h3q.freebuff.site/map) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/) |

Blog posts: [the first finished set](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/rust-ports-launch),
[why port Rails gems](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/why-rust-ports),
[Sidekiq's wire format](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/sidekiq-wire-format),
[toggles](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/flags-without-a-service),
[inbound-email](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/webhook-to-inbox),
[the Go auth port](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/go-auth-port), plus the 106 new
how-and-why posts listed below.

### Rails gems — 67 new ports

| Project | Version | What it is | Links |
|---|---|---|---|
| [accept-language](https://github.com/Bindles/accept-language) | 0.1.0 | Accept-Language header parsing and language negotiation shaped like the http_accept_language gem. | [README](https://github.com/Bindles/accept-language#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/accept-language) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/accept-language-how-and-why) |
| [acts-as-list](https://github.com/Bindles/acts-as-list) | 0.1.0 | Dense ordered lists with move operations and scoped lists shaped like the acts_as_list gem. | [README](https://github.com/Bindles/acts-as-list#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/acts-as-list) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/acts-as-list-how-and-why) |
| [ancestry](https://github.com/Bindles/ancestry) | 0.1.0 | Materialized-path ids and an in-memory tree with orphan strategies shaped like the ancestry gem. | [README](https://github.com/Bindles/ancestry#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/ancestry) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/ancestry-how-and-why) |
| [blueprinter](https://github.com/Bindles/blueprinter) | 0.1.0 | JSON presenters shaped like the blueprinter gem: fields, identifiers, views, associations, roots and render-many. | [README](https://github.com/Bindles/blueprinter#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/blueprinter) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/blueprinter-how-and-why) |
| [cancan](https://github.com/Bindles/cancan) | 0.1.0 | Authorization rules shaped like the cancancan gem: allow and deny rules, guards, wildcards and accessible_by filtering. | [README](https://github.com/Bindles/cancan#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/cancan) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/cancan-how-and-why) |
| [carrierwave](https://github.com/Bindles/carrierwave) | 0.1.0 | File uploader core shaped like the carrierwave gem: filename sanitizing, store paths, URLs, versions and a Storage trait. | [README](https://github.com/Bindles/carrierwave#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/carrierwave) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/carrierwave-how-and-why) |
| [chronic-duration](https://github.com/Bindles/chronic-duration) | 0.1.0 | Human duration parsing and formatting shaped like the chronic_duration gem. | [README](https://github.com/Bindles/chronic-duration#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/chronic-duration) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/chronic-duration-how-and-why) |
| [counter-cache](https://github.com/Bindles/counter-cache) | 0.1.0 | Counter caches shaped like counter_culture: configs, increment and decrement, conditional counters and rebuilds. | [README](https://github.com/Bindles/counter-cache#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/counter-cache) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/counter-cache-how-and-why) |
| [data-uri](https://github.com/Bindles/data-uri) | 0.1.0 | Data URI parsing and building shaped like the data_uri gem: media type, parameters, base64 and percent encoding. | [README](https://github.com/Bindles/data-uri#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/data-uri) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/data-uri-how-and-why) |
| [doorkeeper](https://github.com/Bindles/doorkeeper) | 0.1.0 | OAuth 2 provider core shaped like the doorkeeper gem: clients, scopes, codes, tokens, refresh and revocation. | [README](https://github.com/Bindles/doorkeeper#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/doorkeeper) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/doorkeeper-how-and-why) |
| [double-entry](https://github.com/Bindles/double-entry) | 0.1.0 | An in-memory double-entry ledger with accounts, transfers, lines and running balances shaped like the double_entry gem. | [README](https://github.com/Bindles/double-entry#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/double-entry) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/double-entry-how-and-why) |
| [dry-monads](https://github.com/Bindles/dry-monads) | 0.1.0 | Result and Maybe monads shaped like dry-monads: map, and_then, or_else, unwrap and collection helpers. | [README](https://github.com/Bindles/dry-monads#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/dry-monads) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/dry-monads-how-and-why) |
| [dry-types](https://github.com/Bindles/dry-types) | 0.1.0 | Typed coercions and constraints shaped like dry-types: strings, integers, floats, booleans and bounds. | [README](https://github.com/Bindles/dry-types#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/dry-types) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/dry-types-how-and-why) |
| [email-address](https://github.com/Bindles/email-address) | 0.1.0 | Strict email address parsing and normalization shaped like the email_address gem: mailbox, tag, domain, canonical form, redaction and provider detection. | [README](https://github.com/Bindles/email-address#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/email-address) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/email-address-how-and-why) |
| [enumerize](https://github.com/Bindles/enumerize) | 0.1.0 | Enum attributes shaped like the enumerize gem: named values, labels, validation, predicates and value filters. | [README](https://github.com/Bindles/enumerize#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/enumerize) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/enumerize-how-and-why) |
| [fastimage](https://github.com/Bindles/fastimage) | 0.1.0 | Image format, dimensions and animation detection from bytes, shaped like the fastimage gem. | [README](https://github.com/Bindles/fastimage#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/fastimage) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/fastimage-how-and-why) |
| [friendly-id](https://github.com/Bindles/friendly-id) | 0.1.0 | Slug generation, uniqueness and history shaped like the friendly_id gem. | [README](https://github.com/Bindles/friendly-id#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/friendly-id) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/friendly-id-how-and-why) |
| [fugit](https://github.com/Bindles/fugit) | 0.1.0 | Cron, duration and natural-language schedule parsing shaped like the fugit gem: parse cron expressions, compute next and previous times. | [README](https://github.com/Bindles/fugit#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/fugit) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/fugit-how-and-why) |
| [hashid](https://github.com/Bindles/hashid) | 0.1.0 | Hashids for Rust: reversible, obfuscated ids from integers with salt, minimum length and custom alphabet. | [README](https://github.com/Bindles/hashid#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/hashid) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/hashid-how-and-why) |
| [html-entities](https://github.com/Bindles/html-entities) | 0.1.0 | HTML named and numeric entity encoding and decoding shaped like the htmlentities gem. | [README](https://github.com/Bindles/html-entities#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/html-entities) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/html-entities-how-and-why) |
| [httparty](https://github.com/Bindles/httparty) | 0.1.0 | HTTP client core shaped like the httparty gem: request building, headers, basic auth and redirects over a Transport trait. | [README](https://github.com/Bindles/httparty#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/httparty) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/httparty-how-and-why) |
| [icalendar](https://github.com/Bindles/icalendar) | 0.1.0 | iCalendar (RFC 5545) parsing and generation shaped like the icalendar gem: calendars, events, todos, alarms, line folding and escaping. | [README](https://github.com/Bindles/icalendar#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/icalendar) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/icalendar-how-and-why) |
| [ice-cube](https://github.com/Bindles/ice-cube) | 0.1.0 | Recurrence rules shaped like the ice_cube gem: daily, weekly, monthly and yearly schedules, count and until limits, exceptions and RRULE parsing. | [README](https://github.com/Bindles/ice-cube#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/ice-cube) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/ice-cube-how-and-why) |
| [impressionist](https://github.com/Bindles/impressionist) | 0.1.0 | Impression tracking shaped like the impressionist gem: records, unique views, per-user counts, has_seen and resets. | [README](https://github.com/Bindles/impressionist#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/impressionist) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/impressionist-how-and-why) |
| [inflector](https://github.com/Bindles/inflector) | 0.1.0 | ActiveSupport-style English inflections for Rust: pluralize, singularize, camelize, underscore, humanize, parameterize and friends. | [README](https://github.com/Bindles/inflector#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/inflector) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/inflector-how-and-why) |
| [interactor](https://github.com/Bindles/interactor-rs) | 0.1.0 | Service objects and organizers shaped like the interactor gem: shared context, fail with a key and message, and roll back prior steps in reverse. | [README](https://github.com/Bindles/interactor-rs#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/interactor) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/interactor-how-and-why) |
| [interactor (hooks)](https://github.com/Bindles/interactor) | 0.1.0 | Service objects with typed state, before/after/around hooks, organizers and reverse rollback, with zero dependencies. | [README](https://github.com/Bindles/interactor#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/interactor-hooks) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/interactor-hooks-how-and-why) |
| [jbuilder](https://github.com/Bindles/jbuilder-rs) | 0.1.0 | JSON template builder DSL shaped like the jbuilder gem, with an in-memory JSON value and escaping. | [README](https://github.com/Bindles/jbuilder-rs#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jbuilder) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jbuilder-how-and-why) |
| [jwt-auth](https://github.com/Bindles/jwt-auth) | 0.1.0 | JSON Web Token authentication shaped like the jwt and knock gems: HS256/384/512, claim validation, revocation and an optional axum extractor. | [README](https://github.com/Bindles/jwt-auth#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jwt-auth) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jwt-auth-how-and-why) |
| [lockbox](https://github.com/Bindles/lockbox) | 0.1.0 | Application-level attribute encryption with blind indexes shaped like the lockbox gem: AES-256-GCM, associated context, key generation, base64 keys and HMAC blind indexes. | [README](https://github.com/Bindles/lockbox#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/lockbox) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/lockbox-how-and-why) |
| [lograge](https://github.com/Bindles/lograge) | 0.1.0 | Single-line request logs shaped like the lograge gem: base fields, parameter filtering, custom fields and level mapping. | [README](https://github.com/Bindles/lograge#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/lograge) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/lograge-how-and-why) |
| [mail](https://github.com/Bindles/mail) | 0.1.0 | RFC 5322 and MIME email parsing shaped like the mail gem: headers, encoded words, addresses, dates, multipart bodies, transfer encodings, charsets and attachments. | [README](https://github.com/Bindles/mail#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/mail) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/mail-how-and-why) |
| [marcel](https://github.com/Bindles/marcel) | 0.1.0 | MIME type detection by magic bytes and filename extension, shaped like the marcel gem. | [README](https://github.com/Bindles/marcel#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/marcel) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/marcel-how-and-why) |
| [meta-tags](https://github.com/Bindles/meta-tags) | 0.1.0 | Meta tag builder shaped like the meta-tags gem: title, description, canonical, Open Graph, Twitter, escaping and removal. | [README](https://github.com/Bindles/meta-tags#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/meta-tags) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/meta-tags-how-and-why) |
| [mobility](https://github.com/Bindles/mobility) | 0.1.0 | Translated attributes shaped like the mobility gem: per-locale storage, fallbacks, deletion and locale lists. | [README](https://github.com/Bindles/mobility#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/mobility) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/mobility-how-and-why) |
| [money](https://github.com/Bindles/money) | 0.1.0 | Money and currency values shaped like Ruby's money and monetize gems: ISO 4217 currencies, arithmetic, allocation, parsing, formatting and exchange rates. | [README](https://github.com/Bindles/money#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/money) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/money-how-and-why) |
| [noticed](https://github.com/Bindles/noticed) | 0.1.0 | Notification pipeline shaped like the noticed gem: recipients, params, channels, read state and grouping. | [README](https://github.com/Bindles/noticed#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/noticed) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/noticed-how-and-why) |
| [omniauth](https://github.com/Bindles/omniauth) | 0.1.0 | OmniAuth-shaped multi-provider authentication core: strategy registry, state and nonce checks, callback parsing. | [README](https://github.com/Bindles/omniauth#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/omniauth) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/omniauth-how-and-why) |
| [pagy](https://github.com/Bindles/pagy) | 0.1.0 | Offset pagination shaped like the pagy gem: page math, overflow modes, series with gaps, metadata, Link headers and an optional axum extractor. | [README](https://github.com/Bindles/pagy#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/pagy) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/pagy-how-and-why) |
| [paper-trail](https://github.com/Bindles/paper-trail) | 0.1.0 | Version snapshots, diffs and restore shaped like the paper_trail gem, with an in-memory store and a store trait. | [README](https://github.com/Bindles/paper-trail#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/paper-trail) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/paper-trail-how-and-why) |
| [public-activity](https://github.com/Bindles/public-activity) | 0.1.0 | Activity feed records shaped like the public_activity gem: owner, recipient, trackable and parameters. | [README](https://github.com/Bindles/public-activity#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/public-activity) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/public-activity-how-and-why) |
| [public-suffix](https://github.com/Bindles/public-suffix) | 0.1.0 | Public Suffix List domain parsing shaped like the public_suffix gem: TLD, SLD, TRD, registrable domain, wildcard and exception rules, ICANN and private sections. | [README](https://github.com/Bindles/public-suffix#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/public-suffix) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/public-suffix-how-and-why) |
| [pundit](https://github.com/Bindles/pundit) | 0.1.0 | Authorization policies and scopes shaped like the pundit gem. | [README](https://github.com/Bindles/pundit#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/pundit) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/pundit-how-and-why) |
| [rack-cors](https://github.com/Bindles/rack-cors) | 0.1.0 | CORS policy core shaped like the rack-cors gem: origins, paths, methods, headers, credentials, max age and preflight. | [README](https://github.com/Bindles/rack-cors#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/rack-cors) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/rack-cors-how-and-why) |
| [ransack](https://github.com/Bindles/ransack) | 0.1.0 | Search, filter and sort query strings shaped like the ransack gem: parsed q[...] predicates over JSON records with sorting. | [README](https://github.com/Bindles/ransack#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/ransack) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/ransack-how-and-why) |
| [request-store](https://github.com/Bindles/request-store) | 0.1.0 | Request-scoped key-value storage shaped like the request_store gem, built on tokio task-locals, with an optional axum middleware. | [README](https://github.com/Bindles/request-store#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/request-store) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/request-store-how-and-why) |
| [rolify](https://github.com/Bindles/rolify) | 0.1.0 | Global and resource-scoped role assignments with subject and role queries shaped like the rolify gem. | [README](https://github.com/Bindles/rolify#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/rolify) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/rolify-how-and-why) |
| [rotp](https://github.com/Bindles/rotp) | 0.1.0 | HOTP and TOTP one-time passwords shaped like the rotp gem: Base32 secrets, RFC 4226/6238 codes, drift windows and otpauth provisioning URIs. | [README](https://github.com/Bindles/rotp#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/rotp) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/rotp-how-and-why) |
| [scientist](https://github.com/Bindles/scientist) | 0.1.0 | A/B experiments shaped like GitHub's scientist gem: control and candidates, comparators, mismatch reports, ignore and raise modes. | [README](https://github.com/Bindles/scientist#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/scientist) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/scientist-how-and-why) |
| [secure-headers](https://github.com/Bindles/secure-headers) | 0.1.0 | Security response headers shaped like the secure_headers gem: CSP, HSTS, frame options, referrer policy, permissions policy and an optional axum middleware. | [README](https://github.com/Bindles/secure-headers#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/secure-headers) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/secure-headers-how-and-why) |
| [settings](https://github.com/Bindles/settings) | 0.1.0 | Layered settings with deep merge, typed dot-path access and environment overrides, shaped like the config gem. | [README](https://github.com/Bindles/settings#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/settings) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/settings-how-and-why) |
| [state-machine](https://github.com/Bindles/state-machine) | 0.1.0 | State machines, events, guards and callbacks shaped like the aasm gem. | [README](https://github.com/Bindles/state-machine#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/state-machine) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/state-machine-how-and-why) |
| [strong-migrations](https://github.com/Bindles/strong-migrations) | 0.1.0 | Migration safety checker shaped like the strong_migrations gem: safe and dangerous operations, reasons, alternatives and allowlist. | [README](https://github.com/Bindles/strong-migrations#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/strong-migrations) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/strong-migrations-how-and-why) |
| [strong-password](https://github.com/Bindles/strong-password) | 0.1.0 | Password strength policy with common-password, repeat and sequence checks shaped like the strong_password gem. | [README](https://github.com/Bindles/strong-password#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/strong-password) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/strong-password-how-and-why) |
| [taggable](https://github.com/Bindles/taggable) | 0.1.0 | Tag list parsing, in-memory taggings, counts and tag queries shaped like the acts-as-taggable-on gem. | [README](https://github.com/Bindles/taggable#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/taggable) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/taggable-how-and-why) |
| [timecop](https://github.com/Bindles/timecop) | 0.1.0 | Clock trait, fixed clock and thread-local freeze/travel helpers for tests, shaped like the timecop gem. | [README](https://github.com/Bindles/timecop#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/timecop) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/timecop-how-and-why) |
| [truncate-html](https://github.com/Bindles/truncate-html) | 0.1.0 | HTML-aware text truncation that keeps open tags balanced, shaped like the truncate_html gem. | [README](https://github.com/Bindles/truncate-html#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/truncate-html) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/truncate-html-how-and-why) |
| [turbo-rails](https://github.com/Bindles/turbo-rails) | 0.1.0 | Server-side Turbo helpers shaped like the turbo-rails gem: turbo-stream tags, turbo-frame tags, request detection and optional axum responses. | [README](https://github.com/Bindles/turbo-rails#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/turbo-rails) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/turbo-rails-how-and-why) |
| [useragent](https://github.com/Bindles/useragent) | 0.1.0 | User-agent parsing shaped like the useragent gem: browser, version, OS, device and bot detection. | [README](https://github.com/Bindles/useragent#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/useragent) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/useragent-how-and-why) |
| [validation](https://github.com/Bindles/validation) | 0.1.0 | Declarative schema validation with messages shaped like dry-validation. | [README](https://github.com/Bindles/validation#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/validation) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/validation-how-and-why) |
| [vcard](https://github.com/Bindles/vcard) | 0.1.0 | vCard 3.0 and 4.0 parsing and generation shaped like the vcard gem. | [README](https://github.com/Bindles/vcard#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/vcard) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/vcard-how-and-why) |
| [vcr](https://github.com/Bindles/vcr) | 0.1.0 | HTTP record and replay shaped like the vcr gem: cassettes, request matchers, record modes and header filtering. | [README](https://github.com/Bindles/vcr#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/vcr) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/vcr-how-and-why) |
| [view-component](https://github.com/Bindles/view-component) | 0.1.0 | Server-side component builder shaped like view_component: templates, attributes, slots, escaping and collection rendering. | [README](https://github.com/Bindles/view-component#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/view-component) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/view-component-how-and-why) |
| [wisper](https://github.com/Bindles/wisper-rs) | 0.1.0 | Typed publish and subscribe events shaped like the wisper gem. | [README](https://github.com/Bindles/wisper-rs#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/wisper) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/wisper-how-and-why) |
| [wisper (listeners)](https://github.com/Bindles/wisper) | 0.1.0 | Typed publish-subscribe with local, global and temporary listeners, with zero dependencies. | [README](https://github.com/Bindles/wisper#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/wisper-listeners) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/wisper-listeners-how-and-why) |
| [wizard](https://github.com/Bindles/wizard) | 0.1.0 | In-memory wizard step tracking with ordered steps, jumps and finish state shaped like the wicked gem. | [README](https://github.com/Bindles/wizard#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/wizard) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/wizard-how-and-why) |
| [working-hours](https://github.com/Bindles/working-hours) | 0.1.0 | Working-hours arithmetic shaped like the working_hours gem: per-day schedules, holidays, seconds between dates, add and subtract working time. | [README](https://github.com/Bindles/working-hours#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/working-hours) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/working-hours-how-and-why) |

### Python packages — 39 new ports

| Project | Version | What it is | Links |
|---|---|---|---|
| [babel](https://github.com/Bindles/babel) | 0.1.0 | Locale-aware number, currency, date and time formatting shaped like Babel. | [README](https://github.com/Bindles/babel#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/babel) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/babel-how-and-why) |
| [base58](https://github.com/Bindles/base58) | 0.1.0 | Bitcoin base58 encoding and decoding with custom alphabets, shaped like the base58 package. | [README](https://github.com/Bindles/base58#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/base58) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/base58-how-and-why) |
| [bleach](https://github.com/Bindles/bleach) | 0.1.0 | HTML sanitizing with allowlists for tags, attributes and protocols shaped like bleach. | [README](https://github.com/Bindles/bleach#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/bleach) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/bleach-how-and-why) |
| [cachetools](https://github.com/Bindles/cachetools) | 0.1.0 | Bounded caches (FIFO, LRU, LFU, MRU, RR, TTL) shaped like cachetools. | [README](https://github.com/Bindles/cachetools#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/cachetools) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/cachetools-how-and-why) |
| [configparser](https://github.com/Bindles/configparser) | 0.1.0 | INI config parsing/writing with DEFAULT inheritance, interpolation and typed getters shaped like Python configparser. | [README](https://github.com/Bindles/configparser#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/configparser) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/configparser-how-and-why) |
| [croniter](https://github.com/Bindles/croniter) | 0.1.0 | Cron expression parsing and next/previous iteration shaped like croniter (6-field order has seconds last). | [README](https://github.com/Bindles/croniter#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/croniter) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/croniter-how-and-why) |
| [dateutil](https://github.com/Bindles/dateutil) | 0.1.0 | Relative deltas, flexible date parsing and RFC 5545 recurrence rules shaped like python-dateutil. | [README](https://github.com/Bindles/dateutil#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/dateutil) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/dateutil-how-and-why) |
| [deepdiff](https://github.com/Bindles/deepdiff) | 0.1.0 | Deep diff and patch over JSON values with root-path strings shaped like deepdiff. | [README](https://github.com/Bindles/deepdiff#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/deepdiff) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/deepdiff-how-and-why) |
| [dotenv](https://github.com/Bindles/dotenv-rs) | 0.1.0 | .env parsing with quotes, export prefix, comments and variable interpolation shaped like python-dotenv. | [README](https://github.com/Bindles/dotenv-rs#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/dotenv) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/dotenv-how-and-why) |
| [feedparser](https://github.com/Bindles/feedparser) | 0.1.0 | RSS 2.0 and Atom 1.0 feed parsing shaped like feedparser. | [README](https://github.com/Bindles/feedparser#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/feedparser) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/feedparser-how-and-why) |
| [fernet](https://github.com/Bindles/fernet) | 0.1.0 | Authenticated symmetric tokens (Fernet specification: AES-128-CBC + HMAC-SHA256) shaped like cryptography.fernet. | [README](https://github.com/Bindles/fernet#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/fernet) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/fernet-how-and-why) |
| [filelock](https://github.com/Bindles/filelock) | 0.1.0 | Cross-process file locking with timeout and polling shaped like the filelock package, using std file locks. | [README](https://github.com/Bindles/filelock#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/filelock) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/filelock-how-and-why) |
| [glom](https://github.com/Bindles/glom) | 0.1.0 | Dot-path access, assignment and deletion over JSON values shaped like glom. | [README](https://github.com/Bindles/glom#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/glom) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/glom-how-and-why) |
| [humanize](https://github.com/Bindles/humanize) | 0.1.0 | Human-readable numbers, sizes and time deltas shaped like python-humanize. | [README](https://github.com/Bindles/humanize#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/humanize) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/humanize-how-and-why) |
| [inflect](https://github.com/Bindles/inflect) | 0.1.0 | English word inflections shaped like the inflection package: pluralize, singularize, camelize, underscore, ordinalize and friends. | [README](https://github.com/Bindles/inflect#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/inflect) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/inflect-how-and-why) |
| [isodate](https://github.com/Bindles/isodate) | 0.1.0 | ISO 8601 date, time, duration and interval parsing/formatting shaped like the isodate package. | [README](https://github.com/Bindles/isodate#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/isodate) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/isodate-how-and-why) |
| [itsdangerous](https://github.com/Bindles/itsdangerous) | 0.1.0 | Signed values, timestamps and timed URL-safe serializers shaped like itsdangerous. | [README](https://github.com/Bindles/itsdangerous#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/itsdangerous) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/itsdangerous-how-and-why) |
| [jsonpatch](https://github.com/Bindles/jsonpatch) | 0.1.0 | RFC 6902 JSON Patch parsing and application with typed operations, shaped like Python's jsonpatch package. | [README](https://github.com/Bindles/jsonpatch#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jsonpatch) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jsonpatch-how-and-why) |
| [jsonpointer](https://github.com/Bindles/jsonpointer) | 0.1.0 | RFC 6901 JSON Pointer parsing, resolution, set and remove helpers shaped like Python's jsonpointer package. | [README](https://github.com/Bindles/jsonpointer#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jsonpointer) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jsonpointer-how-and-why) |
| [jsonschema](https://github.com/Bindles/jsonschema) | 0.1.0 | JSON Schema validation (draft 7/2020-12 core keywords, local $ref) shaped like the jsonschema package. | [README](https://github.com/Bindles/jsonschema#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jsonschema) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jsonschema-how-and-why) |
| [jwt](https://github.com/Bindles/jwt) | 0.1.0 | JSON Web Tokens (HS256/HS384/HS512) with claim validation shaped like PyJWT. | [README](https://github.com/Bindles/jwt#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/jwt) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/jwt-how-and-why) |
| [markdown](https://github.com/Bindles/markdown) | 0.1.0 | Markdown to HTML conversion (core syntax plus pipe tables) shaped like Python-Markdown. | [README](https://github.com/Bindles/markdown#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/markdown) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/markdown-how-and-why) |
| [markupsafe](https://github.com/Bindles/markupsafe) | 0.1.0 | HTML-safe string type and escaping shaped like MarkupSafe. | [README](https://github.com/Bindles/markupsafe#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/markupsafe) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/markupsafe-how-and-why) |
| [more-itertools](https://github.com/Bindles/more-itertools) | 0.1.0 | Iterator recipe helpers (chunked, windowed, pairwise, unique_everseen, roundrobin, grouper and more) shaped like more-itertools. | [README](https://github.com/Bindles/more-itertools#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/more-itertools) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/more-itertools-how-and-why) |
| [nanoid](https://github.com/Bindles/nanoid) | 0.1.0 | Compact URL-safe random ids shaped like the nanoid Python package. | [README](https://github.com/Bindles/nanoid#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/nanoid) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/nanoid-how-and-why) |
| [num2words](https://github.com/Bindles/num2words) | 0.1.0 | Convert numbers to words in English, French, German and Spanish. | [README](https://github.com/Bindles/num2words#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/num2words) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/num2words-how-and-why) |
| [passlib](https://github.com/Bindles/passlib) | 0.1.0 | PBKDF2 password hashing and verification shaped like passlib's pbkdf2_sha256/pbkdf2_sha512 handlers. | [README](https://github.com/Bindles/passlib#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/passlib) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/passlib-how-and-why) |
| [pyotp](https://github.com/Bindles/pyotp) | 0.1.0 | HOTP/TOTP one-time passwords and provisioning URIs shaped like PyOTP. | [README](https://github.com/Bindles/pyotp#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/pyotp) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/pyotp-how-and-why) |
| [pyphen](https://github.com/Bindles/pyphen) | 0.1.0 | Liang hyphenation patterns and dictionary parsing shaped like pyphen. | [README](https://github.com/Bindles/pyphen#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/pyphen) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/pyphen-how-and-why) |
| [requests](https://github.com/Bindles/requests) | 0.1.0 | HTTP request building, sessions, redirects and JSON decoding shaped like requests, over a pluggable Transport trait. | [README](https://github.com/Bindles/requests#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/requests) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/requests-how-and-why) |
| [schedule](https://github.com/Bindles/schedule) | 0.1.0 | Human-friendly job scheduling shaped like the schedule package: intervals, at-times, tags and run_pending. | [README](https://github.com/Bindles/schedule#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/schedule) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/schedule-how-and-why) |
| [semver-lite](https://github.com/Bindles/semver-lite) | 0.1.0 | Semantic Versioning 2.0.0 parsing, display and precedence comparison, shaped like the semver Python package. | [README](https://github.com/Bindles/semver-lite#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/semver-lite) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/semver-lite-how-and-why) |
| [shortuuid](https://github.com/Bindles/shortuuid) | 0.1.0 | Short, ambiguity-free UUID encoding shaped like the shortuuid package. | [README](https://github.com/Bindles/shortuuid#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/shortuuid) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/shortuuid-how-and-why) |
| [slugify](https://github.com/Bindles/slugify) | 0.1.0 | URL-friendly slugs shaped like python-slugify: transliteration, replacements, stopwords, word-boundary truncation. | [README](https://github.com/Bindles/slugify#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/slugify) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/slugify-how-and-why) |
| [tabulate](https://github.com/Bindles/tabulate) | 0.1.0 | Plain-text and HTML tables with headers, alignment and numeric detection shaped like tabulate. | [README](https://github.com/Bindles/tabulate#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/tabulate) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/tabulate-how-and-why) |
| [tenacity](https://github.com/Bindles/tenacity) | 0.1.0 | Retry loops with stop/wait policies shaped like tenacity, with injectable sleepers for deterministic tests. | [README](https://github.com/Bindles/tenacity#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/tenacity) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/tenacity-how-and-why) |
| [titlecase](https://github.com/Bindles/titlecase) | 0.1.0 | Smart title casing shaped like Python titlecase 2.4.1. | [README](https://github.com/Bindles/titlecase#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/titlecase) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/titlecase-how-and-why) |
| [transitions](https://github.com/Bindles/transitions) | 0.1.0 | State machines with triggers, conditions, unless, before/after/enter/exit callbacks shaped like python-transitions. | [README](https://github.com/Bindles/transitions#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/transitions) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/transitions-how-and-why) |
| [werkzeug](https://github.com/Bindles/werkzeug) | 0.1.0 | URL rule matching and building with converters, methods and redirects shaped like werkzeug's routing module. | [README](https://github.com/Bindles/werkzeug#readme) · [docs](https://bindles-rust-ports-7k5h3q.freebuff.site/docs/werkzeug) · [how and why](https://bindles-rust-ports-7k5h3q.freebuff.site/blog/werkzeug-how-and-why) |

The 113 repositories carry the `rustports` topic:
the 67 Rails crate repositories, the 39 live Python
crate repositories, the 5 earlier Rust repositories, `ironauth` and
`rust-ports`. Each
crate has tests and CI, and each README, guide and post links back to this
section.

**Not on crates.io yet.** The install docs use git dependencies. The metadata
is ready, and the publish steps are in the [release checklist](RELEASE.md):
name checks, one dry run per crate, publish order, the version-dependency
switch and the map and site updates.

## Websites and writing

| Site | What is on it |
|---|---|
| [bindles.github.io](https://bindles.github.io/) | My portfolio page |
| [bindles.github.io/zeta](https://bindles.github.io/zeta/) | The Zeta project page: what it does, the numbers, how to install it |
| [Zeta blog post](https://github.com/Bindles/zeta/blob/main/docs/BLOG.md) | Why I built it, how the prompt stays fast, and what is still missing |
| [bindlez.github.io](https://bindlez.github.io/) | The projects site for my `bindlez` account |
| [knuth-eye live atlas](https://knuth-eye-x8hmgc.freebuff.site/demo/) | The interactive CPU profile demo: critical set, coverage, timeline, hot lines and quality |
| [knuth-eye launch note](https://knuth-eye-x8hmgc.freebuff.site/blog/) | Why a flamegraph needs a second act, and how the profile atlas works |
| [Codefield preview](https://bindlez.github.io/codefield-learning/) | A learning workspace you can open in the browser |
| [FairyCodex](https://bindlez.github.io/fairycodex/) | The fairy reroll planner, running as a single page |
| [BDO Vision demos](https://bindlez.github.io/bdo-vision/) | A gallery of the BDO Vision tools, with sample data |
| [RaidHuddle project site](https://raidhuddle.freebuff.site/) | The project page for the offline raid companion: features, screenshots, architecture, data and licences |
| [railui project page](https://bindles.github.io/railui.html) | The native CRUD framework in Rust and GPUI: what it does, screenshots and how 1.0 works |
| [railui 1.0 launch note](https://bindles.github.io/railui-1-0.html) | The 1.0 release and hot-reload story |
| [Bufferx launch note](https://bindles.github.io/bufferx.html) | What Bufferx does today, what it never does, and what comes next |
| [Bufferx live site](https://buffer.freebuff.site) | The public product page for the control room: Home, Drive, Network, Work, Recap and Fleet |
| [Filex site](https://filex-9a9bz1.freebuff.site/) | The Filex project page: how the Windows workspace watches folders, warns before work goes missing and keeps files in place |
| [Keyflow site](https://keyflow-qc9rul.freebuff.site/) | The Keyflow project page and blog, with the typing course app at [/app/](https://keyflow-qc9rul.freebuff.site/app/) |
| [Trainer Companion app](https://trainer-companion-wjxl2c.freebuff.site) | The live web app for the offline-first Pokémon GO companion: collection, PvP ranks, raid parties and a three-hour plan |

## Skills

| Skill | What it does | Open |
|---|---|---|
| [parallel-delivery](https://github.com/Bindles/skills) | Turns independent work into file-disjoint cards, runs flat waves, integrates between waves, and verifies agent claims. | [SKILL.md](https://github.com/Bindles/skills/blob/main/parallel-delivery/SKILL.md) · [web copy](https://bindles.github.io/skills/) |

It is a plain repository file. Freebuff does not auto-load it.

## Contribution record

[**contributions**](https://github.com/Bindles/contributions) lists the pull
requests I have open, with the issue, head commit and diff size. It also has
notes and check results for selected work. **24 open, 162 merged** (17 Dec 2026). The open
list is in
[CONTRIBUTIONS.md](https://github.com/Bindles/contributions/blob/main/CONTRIBUTIONS.md#open-pull-requests).

A few I would show first:

- [BaaRai/ARTEX #1493](https://github.com/BaaRai/ARTEX/pull/1493),
  [#1496](https://github.com/BaaRai/ARTEX/pull/1496) and
  [#1497](https://github.com/BaaRai/ARTEX/pull/1497) — a sandbox call that ends
  on its own context no longer pauses the task as a runner outage, a legacy
  single-host scope row is promoted on approval, and seed intents get a
  10-minute floor with transport timeouts kept as `sandbox_unavailable`. All
  three merged.
- [jpechaves/steam_api #197](https://github.com/jpechaves/steam_api/pull/197) —
  the gemspec declares `json >= 2.0, < 4` and the metadata warnings are gone.
  Merged after review.
- [rails/importmap-rails #339](https://github.com/rails/importmap-rails/pull/339) —
  the CLI read one importmap file and ignored the rest. I also diagnosed a test
  engine that loaded its routes twice and failed 34 CI jobs. All 45 checks pass.
- [tokio-rs/bytes #881](https://github.com/tokio-rs/bytes/pull/881) — added
  `Bytes::try_slice`, which returns `None` where `slice` panics. 1,330 tests pass.
- [erkamyaman/rust-anything #1541](https://github.com/erkamyaman/rust-anything/pull/1541), [#1784](https://github.com/erkamyaman/rust-anything/pull/1784) —
  two analyzer fixes, merged after review.

## Apps and tools (`Bindles` account)

| Project | What it is | Stack |
|---|---|---|
| [Filex](https://github.com/Bindles/filex) | A local-first Windows workspace that watches your folders and warns before work goes missing. Your files stay where they are. | Rust, SQLite, GPUI |
| [Keyflow](https://github.com/Bindles/keyflow) | A local-only typing course with 45 lessons, three tracks, adaptive review and a live finger guide. No account, no sync. | TypeScript, React |
| [Trainer Companion](https://github.com/Bindles/trainer-companion) | An offline-first Pokémon GO companion for iOS, Android and web: appraisal scans, collection, PvP ranks, raid parties and plans. | TypeScript |

## Apps and tools (`bindlez` account)

| Project | What it is | Stack |
|---|---|---|
| [fuel](https://github.com/bindlez/fuel) | A local-first calorie and training tracker that opens instantly and works offline | TypeScript |
| [doubloon](https://github.com/bindlez/doubloon) | A Fortnite companion that reads your screen: chests, passes and the honest odds. No injection, no game memory touched. | Rust, Win32 |
| [fairycodex](https://github.com/bindlez/fairycodex) | A Black Desert Online fairy planner: skill wishlist, exact roll probabilities and a record of each reroll (version 36.1) | HTML |
| [keyless](https://github.com/bindlez/keyless) | One keyboard and mouse across two Windows PCs: discovery, per-user installers and a portable setup folder | Rust |
| [bdo-vision](https://github.com/bindlez/bdo-vision) | A Black Desert Online companion: craft planner, recipe search, inventory reading and timers | HTML |
| [bdo-companion](https://github.com/bindlez/bdo-companion) | A local C# bridge that serves the BDO Vision planner on `127.0.0.1` | C# |
| [bridgebooking](https://github.com/bindlez/bridgebooking) | A booking app built with Ruby on Rails | Ruby |
| [zeta-1.0.0](https://github.com/bindlez/zeta-1.0.0) | The first public copy of Zeta. The active repository is [Bindles/zeta](https://github.com/Bindles/zeta). | PowerShell |

## Games and game tools

| Project | What it is |
|---|---|
| [aos-build-lab](https://github.com/bindlez/aos-build-lab) | Arena of Solare build lab: two specs, four loadouts, crystals, add-ons and a head-to-head test |
| [fairycodex](https://github.com/bindlez/fairycodex) | Fairy reroll odds for Black Desert Online |
| [bdo-vision](https://github.com/bindlez/bdo-vision) | A craft planner and overlay for Black Desert Online |
| [RaidHuddle](https://github.com/Bindles/raidhuddle) | Offline-first raid companion: IV calculator, league ranks, raid counters, evolution chains and a private party room. Final snapshot, prepared for retirement |
| [Trainer Companion](https://github.com/Bindles/trainer-companion) | Offline-first Pokémon GO companion: appraisal scans, collection, PvP ranks, raid parties and a three-hour plan |

## Learning and practice

| Project | What it is |
|---|---|
| [codefield-learning](https://github.com/bindlez/codefield-learning) | An in-browser workspace: an editor, exercises, notes, and Ruby, JavaScript, Rust and C++ you can run |
| [coding-problems-proj-euler-leetcode](https://github.com/Bindles/coding-problems-proj-euler-leetcode) | LeetCode and Project Euler solutions in several languages, plus notes |
| [leetcode-auto](https://github.com/Bindles/leetcode-auto) | Commits each solved LeetCode problem as I solve it |
| [leetcode-elixir](https://github.com/Bindles/leetcode-elixir) | The same practice in Elixir |

## Engineering checks

Every public project meant for other people follows one checklist: README, run
steps, demo link, live site, description, topics, license, tests and CI.

[Read the checks](QUALITY.md) · [Run the local script](tools/score.sh) ·
[Release checklist for the Rust ports](RELEASE.md)

## Earlier work, 2023 to 2025

These are the 2023 and 2024 projects I kept public when I archived duplicates
and unfinished versions. Live pages are linked where they still run.

| Project | What it is | Stack |
|---|---|---|
| [fancy-blog](https://github.com/Bindles/fancy-blog) | Rails 7 blog with PostgreSQL. | Ruby on Rails, PostgreSQL |
| [superblog](https://github.com/Bindles/superblog) | Early Rails blog layout with Bootstrap and article pages. | Ruby on Rails, Bootstrap |
| [adubb-blog-revive](https://github.com/Bindles/adubb-blog-revive) | Blog with Devise users and posts, revived from earlier Adubb blog versions. | Ruby on Rails, Devise |
| [stockmaster](https://github.com/Bindles/stockmaster) | Early stock manager build. | Ruby on Rails |
| [stockmaster-fv-final-ajax](https://github.com/Bindles/stockmaster-fv-final-ajax) | Stock portfolio with a ticker lookup and AJAX search results. | Ruby on Rails, AJAX |
| [product-manager-vapes](https://github.com/Bindles/product-manager-vapes) | Vape product manager with categories and CRUD pages. | Ruby on Rails |
| [pfetch-ql-final-turbo](https://github.com/Bindles/pfetch-ql-final-turbo) | Product manager that fetches live product prices. | Ruby on Rails, Turbo |
| [shirtmanr-3-shop](https://github.com/Bindles/shirtmanr-3-shop) | T-shirt shop with products, logo and colour pickers, and a cart. | Ruby on Rails |
| [vape-site-x](https://github.com/Bindles/vape-site-x) | Vape product catalogue with product lookup and post pages. | Ruby on Rails, Stimulus |
| [urban-royalty-html](https://github.com/Bindles/urban-royalty-html) | T-shirt shop landing page with a product grid and sizes ([live page](https://urban-royalty-html.vercel.app)). | HTML, Tailwind CSS |
| [pro-wraps](https://github.com/Bindles/pro-wraps) | Car-wrap service landing page with services and advantages ([live page](https://pro-wraps.vercel.app)). | HTML, Tailwind CSS |
| [burger-shop](https://github.com/Bindles/burger-shop) | Burger Bliss restaurant page with menu and deals ([live page](https://burger-shop-rho.vercel.app)). | HTML, Tailwind CSS, JavaScript |
| [portfolio_soft](https://github.com/Bindles/portfolio_soft) | Soft portfolio page with skills, LeetCode, GitHub and project sections. | HTML, Tailwind CSS |
| [instag-phoenix](https://github.com/Bindles/instag-phoenix) | Instagram clone. | Elixir, Phoenix |
| [pokedex-svelte](https://github.com/Bindles/pokedex-svelte) | Svelte Pokédex with generation pages and a data export. | Svelte, TypeScript |
| [cool-products-vue](https://github.com/Bindles/cool-products-vue) | Vue product display with a review form and review list. | Vue, JavaScript |
| [shopify-scraper-go](https://github.com/Bindles/shopify-scraper-go) | Command-line tool that downloads all products from a Shopify store as CSV. | Go |
| [rails-htmx-2-phase2](https://github.com/Bindles/rails-htmx-2-phase2) | Rails and HTMX practice pages: posts and comments, sortable colours, and Pokémon lookups. | Ruby on Rails, HTMX |
| [happycomponents-elastic-path](https://github.com/Bindles/happycomponents-elastic-path) | Component browser with search, notifications and sorting controls. | Ruby on Rails, Stimulus |
| [nick-twitter-x](https://github.com/Bindles/nick-twitter-x) | iConnect social feed with Devise users, profiles, posts, comments and friends. | Ruby on Rails, Devise |
| [devx-redo-v2](https://github.com/Bindles/devx-redo-v2) | DevX social app with feed, friendships, conversations, messages and comments. | Ruby on Rails 8, Devise, Turbo |
| [tweetage_nes](https://github.com/Bindles/tweetage_nes) | Tweet app with users, profiles, tweets and comments. | Ruby on Rails 7 |
| [rails8-post-comments-plus](https://github.com/Bindles/rails8-post-comments-plus) | Rails 8 app with items, posts and nested comments. | Ruby on Rails 8 |
| [speedcode-freestyle](https://github.com/Bindles/speedcode-freestyle) | Rails 8 app with Devise users, profiles, posts and messages. | Ruby on Rails 8, Devise |
| [speedcode-freestyle-part2](https://github.com/Bindles/speedcode-freestyle-part2) | Rails 8 practice app with notes, products, items, tweets and messages. | Ruby on Rails 8, Devise |
| [rails-hartl-ch3](https://github.com/Bindles/rails-hartl-ch3) | Rails demo from the Hartl course. | Ruby on Rails |

[All repositories, newest first](https://github.com/Bindles?tab=repositories&sort=updated)
· [Forks and contributions](https://github.com/Bindles?tab=repositories&type=fork&sort=updated)

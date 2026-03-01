# Habitlist

A local-first daily habit tracker with real-time sync across devices.

## Why?

I have the same TO-DO list every day and it makes me feel good to check off my items as I do them. I hate most todo list apps because:

- I want local first, I don't want to wait for it to load
- I want it on my desktop PC, any browser, on my phone - and sync'd
- I want public accountability. Some days are hard. Knowing people can see me and even react can help a lot.

Eventually I'd like this app to publish to ActivityPub (Fediverse) and ATProto (Bluesky). First I'll get this working on just web.

## Features

- Daily checklist with completion tracking
- Real-time sync across tabs/devices via PubSub
- Drag-and-drop task reordering
- Inline task editing
- Archive/restore tasks
- CRDT-compatible data structures for future offline-first support

## Tech Stack

- **Backend**: Elixir, Phoenix 1.8, Ecto
- **Database**: SQLite
- **Frontend**: Phoenix LiveView, Tailwind CSS, daisyUI

## Prerequisites

- Elixir 1.18+
- Erlang/OTP 27+

## Development Setup

```bash
# Clone the repository
git clone https://codeberg.org/ellyxir/habitlist.git
cd habitlist

# Install dependencies
mix setup

# Start the development server
mix phx.server
```

Visit [http://localhost:4000](http://localhost:4000) in your browser.

## Configuration

### Development

Development uses default settings with a local SQLite database and a mailbox viewer for emails at [http://localhost:4000/dev/mailbox](http://localhost:4000/dev/mailbox).

### Production

Set these environment variables:

| Variable | Required | Description |
|----------|----------|-------------|
| `SECRET_KEY_BASE` | Yes | Generate with `mix phx.gen.secret` |
| `DATABASE_PATH` | Yes | Path to SQLite database file |
| `PHX_HOST` | Yes | Production hostname (e.g., `habitlist.example.com`) |
| `PORT` | No | HTTP port (default: 4000) |
| `SMTP_RELAY` | No | SMTP server hostname |
| `SMTP_PORT` | No | SMTP port (default: 465) |
| `SMTP_SSL` | No | Use SSL (default: true) |
| `SMTP_USERNAME` | If SMTP | SMTP username |
| `SMTP_PASSWORD` | If SMTP | SMTP password |
| `MAILER_FROM` | No | Email "from" address (default: noreply@example.com) |

## Deployment

Build a release:

```bash
MIX_ENV=prod mix release
```

Run migrations in production:

```bash
bin/habitlist eval "Habitlist.Release.migrate"
```

Start the server:

```bash
PHX_SERVER=true bin/habitlist start
```

## Contributing

Yes, contributions are welcome, send a PR!

## License

Copyright 2026 Ellyse Cedeno

Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE) for details.
